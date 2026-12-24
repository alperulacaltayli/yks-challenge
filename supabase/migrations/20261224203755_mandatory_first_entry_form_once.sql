alter table public.profiles
  add column if not exists first_entry_form_completed_at timestamptz;

-- Existing profiles belong to users who already passed the old first-entry flow.
-- Preserve them as exempt; only accounts without a profile must complete it.
update public.profiles
set first_entry_form_completed_at = coalesce(created_at, now())
where first_entry_form_completed_at is null;

create or replace function private.complete_first_entry_form(
  p_username text,
  p_avatar_color text
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_completed_at timestamptz;
begin
  if v_user is null then
    raise exception 'Oturum gerekli.';
  end if;

  if char_length(btrim(coalesce(p_username, ''))) not between 2 and 24 then
    raise exception 'Kullanıcı adı 2 ile 24 karakter arasında olmalı.';
  end if;

  if coalesce(p_avatar_color, '') !~ '^#[0-9A-Fa-f]{6}$' then
    raise exception 'Geçerli bir profil rengi seç.';
  end if;

  insert into public.profiles (
    id, username, avatar_color, first_entry_form_completed_at
  )
  values (
    v_user, btrim(p_username), p_avatar_color, now()
  )
  on conflict (id) do update
    set username = excluded.username,
        avatar_color = excluded.avatar_color,
        first_entry_form_completed_at = now()
    where public.profiles.first_entry_form_completed_at is null
  returning first_entry_form_completed_at into v_completed_at;

  if v_completed_at is null then
    raise exception 'İlk giriş formu daha önce tamamlanmış. Yeniden doldurulamaz.';
  end if;

  return v_completed_at;
end;
$$;

revoke all on function private.complete_first_entry_form(text, text) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.complete_first_entry_form(text, text) to authenticated;

create or replace function public.complete_first_entry_form(
  p_username text,
  p_avatar_color text
)
returns timestamptz
language sql
security invoker
set search_path = ''
as $$
  select private.complete_first_entry_form($1, $2);
$$;

revoke all on function public.complete_first_entry_form(text, text) from public, anon;
grant execute on function public.complete_first_entry_form(text, text) to authenticated;

create or replace function private.admin_list_user_registrations()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if not exists (
    select 1 from private.site_admins a where a.user_id = auth.uid()
  ) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'user_id', u.id,
      'username', p.username,
      'nickname', p.nickname,
      'avatar_color', p.avatar_color,
      'avatar_url', p.avatar_url,
      'registered_at', u.created_at,
      'first_entry_form_completed_at', p.first_entry_form_completed_at,
      'groups', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', c.id,
          'name', c.name,
          'role', cm.role,
          'joined_at', cm.joined_at
        ) order by c.created_at desc)
        from public.challenge_members cm
        join public.challenges c on c.id = cm.challenge_id
        where cm.user_id = u.id
      ), '[]'::jsonb)
    ) order by u.created_at desc
  ), '[]'::jsonb)
  into result
  from auth.users u
  left join public.profiles p on p.id = u.id;

  return result;
end;
$$;