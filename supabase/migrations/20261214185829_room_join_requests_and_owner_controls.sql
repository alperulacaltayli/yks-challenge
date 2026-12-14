create schema if not exists private;

create table if not exists public.challenge_join_requests (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  introduction text not null check (char_length(trim(introduction)) between 20 and 600),
  goal text not null check (char_length(trim(goal)) between 10 and 400),
  destination text not null check (char_length(trim(destination)) between 10 and 400),
  oath_accepted boolean not null default false check (oath_accepted is true),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  unique (challenge_id,user_id)
);

create index if not exists challenge_join_requests_challenge_status_idx
  on public.challenge_join_requests(challenge_id,status,created_at desc);
create index if not exists challenge_join_requests_user_idx
  on public.challenge_join_requests(user_id,created_at desc);

alter table public.challenge_join_requests enable row level security;
revoke all on table public.challenge_join_requests from anon, authenticated;
grant select, update(status) on table public.challenge_join_requests to authenticated;

create policy "Applicants and room owners read join requests"
on public.challenge_join_requests for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.challenges c
    where c.id = challenge_id and c.owner_id = (select auth.uid())
  )
);

create policy "Only room owners decide join requests"
on public.challenge_join_requests for update to authenticated
using (
  exists (
    select 1 from public.challenges c
    where c.id = challenge_id and c.owner_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.challenges c
    where c.id = challenge_id and c.owner_id = (select auth.uid())
  )
);

create or replace function private.submit_join_request(
  p_code text,
  p_introduction text,
  p_goal text,
  p_destination text,
  p_oath_accepted boolean
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_challenge uuid;
  v_request uuid;
  v_status text;
  v_count integer;
begin
  if v_user is null then raise exception 'Oturum gerekli'; end if;
  if p_oath_accepted is distinct from true then raise exception 'Katılım yemini onaylanmalı'; end if;
  if char_length(trim(coalesce(p_introduction,''))) not between 20 and 600 then
    raise exception 'Kendini tanıtma metni 20-600 karakter olmalı';
  end if;
  if char_length(trim(coalesce(p_goal,''))) not between 10 and 400 then
    raise exception 'Hedef metni 10-400 karakter olmalı';
  end if;
  if char_length(trim(coalesce(p_destination,''))) not between 10 and 400 then
    raise exception 'Varış hedefi 10-400 karakter olmalı';
  end if;
  if exists(select 1 from public.challenge_members where user_id=v_user) then
    raise exception 'Zaten bir odaya bağlısın';
  end if;

  select id into v_challenge
  from public.challenges
  where invite_code = upper(trim(coalesce(p_code,'')))
  limit 1;
  if v_challenge is null then raise exception 'Davet kodu geçersiz'; end if;

  select count(*) into v_count from public.challenge_members where challenge_id=v_challenge;
  if v_count >= 50 then raise exception 'Oda kapasitesi dolu'; end if;

  select status into v_status from public.challenge_join_requests
  where challenge_id=v_challenge and user_id=v_user;

  if v_status = 'pending' then raise exception 'Bu oda için zaten bekleyen bir başvurun var'; end if;
  if v_status = 'approved' then raise exception 'Bu başvuru zaten kabul edilmiş'; end if;

  insert into public.challenge_join_requests(
    challenge_id,user_id,introduction,goal,destination,oath_accepted,status
  ) values (
    v_challenge,v_user,trim(p_introduction),trim(p_goal),trim(p_destination),true,'pending'
  )
  on conflict (challenge_id,user_id) do update set
    introduction=excluded.introduction,
    goal=excluded.goal,
    destination=excluded.destination,
    oath_accepted=true,
    status='pending',
    created_at=now(),
    reviewed_at=null
  returning id into v_request;

  return v_request;
end;
$$;

revoke all on function private.submit_join_request(text,text,text,text,boolean) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.submit_join_request(text,text,text,text,boolean) to authenticated;

create or replace function public.request_challenge_join(
  p_code text,
  p_introduction text,
  p_goal text,
  p_destination text,
  p_oath_accepted boolean
) returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.submit_join_request($1,$2,$3,$4,$5);
$$;
revoke all on function public.request_challenge_join(text,text,text,text,boolean) from public, anon;
grant execute on function public.request_challenge_join(text,text,text,text,boolean) to authenticated;

create or replace function private.apply_join_request_decision()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if old.status <> 'pending' or new.status not in ('approved','rejected') then
    raise exception 'Başvuru yalnızca bekleme durumundan karara geçirilebilir';
  end if;
  new.reviewed_at := now();
  if new.status = 'approved' then
    if exists(select 1 from public.challenge_members where user_id=new.user_id) then
      raise exception 'Bu kullanıcı zaten başka bir odaya katılmış';
    end if;
    select count(*) into v_count
      from public.challenge_members where challenge_id=new.challenge_id;
    if v_count >= 50 then raise exception 'Oda kapasitesi dolu'; end if;
    insert into public.challenge_members(challenge_id,user_id,role)
    values(new.challenge_id,new.user_id,'member');
  end if;
  return new;
end;
$$;
revoke all on function private.apply_join_request_decision() from public, anon, authenticated;

drop trigger if exists apply_join_request_decision on public.challenge_join_requests;
create trigger apply_join_request_decision
before update of status on public.challenge_join_requests
for each row execute function private.apply_join_request_decision();

drop function if exists public.join_challenge(text);

grant delete on public.challenge_members to authenticated;
create policy "Room owners remove members"
on public.challenge_members for delete to authenticated
using (
  user_id <> (select auth.uid())
  and exists (
    select 1 from public.challenges c
    where c.id = challenge_id and c.owner_id = (select auth.uid())
  )
);
