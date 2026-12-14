create or replace function public.admin_list_group_messages(p_challenge_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare result jsonb;
begin
  if not exists (
    select 1 from private.site_admins a
    where a.user_id = auth.uid()
  ) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;

  if not exists (
    select 1 from public.challenges c
    where c.id = p_challenge_id
  ) then
    raise exception 'Grup bulunamadı.';
  end if;

  select coalesce(jsonb_agg(to_jsonb(m) order by m.created_at asc), '[]'::jsonb)
  into result
  from (
    select
      cm.id,
      cm.challenge_id,
      cm.user_id,
      cm.body,
      cm.created_at,
      p.username,
      p.avatar_color,
      p.avatar_url
    from public.challenge_messages cm
    left join public.profiles p on p.id = cm.user_id
    where cm.challenge_id = p_challenge_id
    order by cm.created_at desc
    limit 100
  ) m;

  return result;
end;
$$;

revoke all on function public.admin_list_group_messages(uuid) from public, anon;
grant execute on function public.admin_list_group_messages(uuid) to authenticated;
