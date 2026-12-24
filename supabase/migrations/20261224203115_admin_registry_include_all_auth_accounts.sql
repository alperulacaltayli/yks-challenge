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
