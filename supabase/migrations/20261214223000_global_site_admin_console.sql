create schema if not exists private;

create table if not exists private.site_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table private.site_admins enable row level security;
revoke all on private.site_admins from anon, authenticated;
insert into private.site_admins(user_id)
values ('837e9326-6414-45df-82b2-66278935413b')
on conflict (user_id) do nothing;

create or replace function public.admin_list_groups()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare result jsonb;
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', c.id, 'name', c.name, 'invite_code', c.invite_code,
      'owner_id', c.owner_id, 'owner_name', op.username, 'created_at', c.created_at,
      'member_count', (select count(*) from public.challenge_members cm where cm.challenge_id=c.id),
      'pending_count', (select count(*) from public.challenge_join_requests jr where jr.challenge_id=c.id and jr.status='pending'),
      'members', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', cm.user_id, 'username', p.username, 'avatar_color', p.avatar_color,
          'avatar_url', p.avatar_url, 'role', cm.role, 'joined_at', cm.joined_at
        ) order by case when cm.role='owner' then 0 else 1 end, p.username)
        from public.challenge_members cm left join public.profiles p on p.id=cm.user_id
        where cm.challenge_id=c.id
      ), '[]'::jsonb),
      'requests', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', jr.id, 'user_id', jr.user_id, 'username', rp.username,
          'introduction', jr.introduction, 'goal', jr.goal, 'destination', jr.destination,
          'status', jr.status, 'created_at', jr.created_at
        ) order by jr.created_at desc)
        from public.challenge_join_requests jr left join public.profiles rp on rp.id=jr.user_id
        where jr.challenge_id=c.id
      ), '[]'::jsonb)
    ) order by c.created_at desc
  ), '[]'::jsonb) into result
  from public.challenges c left join public.profiles op on op.id=c.owner_id;
  return result;
end;
$$;

create or replace function public.admin_rename_group(p_challenge_id uuid, p_name text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  if length(trim(coalesce(p_name,''))) < 2 or length(trim(p_name)) > 50 then
    raise exception 'Grup adı 2 ile 50 karakter arasında olmalı.';
  end if;
  update public.challenges set name=trim(p_name) where id=p_challenge_id;
  if not found then raise exception 'Grup bulunamadı.'; end if;
end;
$$;

create or replace function public.admin_remove_group_member(p_challenge_id uuid, p_user_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  if exists (select 1 from public.challenges c where c.id=p_challenge_id and c.owner_id=p_user_id) then
    raise exception 'Önce grup sahipliğini başka bir üyeye devretmelisin.';
  end if;
  delete from public.challenge_members where challenge_id=p_challenge_id and user_id=p_user_id;
  if not found then raise exception 'Üye bulunamadı.'; end if;
end;
$$;

create or replace function public.admin_transfer_group_owner(p_challenge_id uuid, p_user_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
declare old_owner uuid;
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  select owner_id into old_owner from public.challenges where id=p_challenge_id for update;
  if old_owner is null then raise exception 'Grup bulunamadı.'; end if;
  if not exists (select 1 from public.challenge_members where challenge_id=p_challenge_id and user_id=p_user_id) then
    raise exception 'Yeni grup sahibi önce grubun üyesi olmalı.';
  end if;
  update public.challenge_members set role='member' where challenge_id=p_challenge_id and user_id=old_owner;
  update public.challenge_members set role='owner' where challenge_id=p_challenge_id and user_id=p_user_id;
  update public.challenges set owner_id=p_user_id where id=p_challenge_id;
end;
$$;

create or replace function public.admin_delete_group(p_challenge_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  delete from public.challenges where id=p_challenge_id;
  if not found then raise exception 'Grup bulunamadı.'; end if;
end;
$$;

create or replace function public.admin_decide_group_request(p_request_id uuid, p_status text)
returns void language plpgsql security definer set search_path = ''
as $$
declare r public.challenge_join_requests%rowtype;
begin
  if not exists (select 1 from private.site_admins a where a.user_id = auth.uid()) then
    raise exception 'Bu işlem için merkezî yönetici yetkisi gerekli.';
  end if;
  if p_status not in ('approved','rejected') then raise exception 'Geçersiz başvuru durumu.'; end if;
  select * into r from public.challenge_join_requests where id=p_request_id for update;
  if not found then raise exception 'Başvuru bulunamadı.'; end if;
  if r.status <> 'pending' then raise exception 'Bu başvuru daha önce değerlendirilmiş.'; end if;
  if p_status='approved' then
    insert into public.challenge_members(challenge_id,user_id,role)
    values (r.challenge_id,r.user_id,'member')
    on conflict (challenge_id,user_id) do nothing;
  end if;
  update public.challenge_join_requests set status=p_status,reviewed_at=now() where id=p_request_id;
end;
$$;

revoke all on function public.admin_list_groups() from public, anon;
revoke all on function public.admin_rename_group(uuid,text) from public, anon;
revoke all on function public.admin_remove_group_member(uuid,uuid) from public, anon;
revoke all on function public.admin_transfer_group_owner(uuid,uuid) from public, anon;
revoke all on function public.admin_delete_group(uuid) from public, anon;
revoke all on function public.admin_decide_group_request(uuid,text) from public, anon;
grant execute on function public.admin_list_groups() to authenticated;
grant execute on function public.admin_rename_group(uuid,text) to authenticated;
grant execute on function public.admin_remove_group_member(uuid,uuid) to authenticated;
grant execute on function public.admin_transfer_group_owner(uuid,uuid) to authenticated;
grant execute on function public.admin_delete_group(uuid) to authenticated;