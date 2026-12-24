create or replace function private.admin_list_user_registrations()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare result jsonb;
begin
  if not exists (
    select 1 from private.site_admins a where a.user_id = auth.uid()
  ) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'user_id', p.id,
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
        where cm.user_id = p.id
      ), '[]'::jsonb)
    ) order by u.created_at desc
  ), '[]'::jsonb)
  into result
  from public.profiles p
  join auth.users u on u.id = p.id;

  return result;
end;
$$;

revoke all on function private.admin_list_user_registrations() from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.admin_list_user_registrations() to authenticated;

create or replace function public.admin_list_user_registrations()
returns jsonb
language sql
security invoker
set search_path = ''
as $$
  select private.admin_list_user_registrations();
$$;

revoke all on function public.admin_list_user_registrations() from public, anon;
grant execute on function public.admin_list_user_registrations() to authenticated;
