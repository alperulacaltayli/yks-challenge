-- YKS Challenge multi-user schema. Run the complete file in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles(
 id uuid primary key references auth.users(id) on delete cascade,
 username text not null check(char_length(trim(username)) between 2 and 24),
 avatar_color text not null default '#9eaf7d',
 avatar_url text,
 created_at timestamptz not null default now()
);
create unique index if not exists profiles_username_lower_uidx on public.profiles(lower(username));

create table if not exists public.challenges(
 id uuid primary key default gen_random_uuid(),
 name text not null default 'YKS 2028 Mücadele Odası',
 invite_code text not null unique,
 owner_id uuid not null references auth.users(id) on delete cascade,
 created_at timestamptz not null default now()
);
create table if not exists public.challenge_members(
 challenge_id uuid not null references public.challenges(id) on delete cascade,
 user_id uuid not null unique references public.profiles(id) on delete cascade,
 role text not null default 'member' check(role in ('owner','member')),
 joined_at timestamptz not null default now(),
 primary key(challenge_id,user_id)
);
create table if not exists public.topic_catalog(
 topic_id text primary key,
 sort_order integer not null unique,
 scheduled_date date not null,
 title text not null
);
create table if not exists public.topic_progress(
 challenge_id uuid not null references public.challenges(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 topic_id text not null references public.topic_catalog(topic_id),
 is_completed boolean not null default false,
 completed_at timestamptz,
 primary key(challenge_id,user_id,topic_id)
);
create table if not exists public.reports(
 id uuid primary key default gen_random_uuid(),
 challenge_id uuid not null references public.challenges(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 topic_id text not null references public.topic_catalog(topic_id),
 body text not null check(char_length(trim(body)) between 1 and 5000),
 duration_minutes integer not null default 0 check(duration_minutes between 0 and 1440),
 created_at timestamptz not null default now()
);
create table if not exists public.test_attempts(
 challenge_id uuid not null references public.challenges(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 topic_id text not null references public.topic_catalog(topic_id),
 test_id text not null,
 completed_at timestamptz not null default now(),
 primary key(challenge_id,user_id,test_id)
);

create or replace function public.is_challenge_member(p_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.challenge_members where challenge_id=p_id and user_id=auth.uid()); $$;

create or replace function public.create_challenge(p_name text default 'YKS 2028 Mücadele Odası')
returns table(challenge_id uuid,invite_code text)
language plpgsql security definer set search_path=public
as $$
declare v_id uuid; v_code text; v_count integer;
begin
 if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
 if exists(select 1 from public.challenge_members where user_id=auth.uid()) then raise exception 'Zaten bir odaya katılmışsın'; end if;
 v_code:=upper(substr(encode(extensions.gen_random_bytes(8),'hex'),1,8));
 insert into public.challenges(name,invite_code,owner_id) values(coalesce(nullif(trim(p_name),''),'YKS 2028 Mücadele Odası'),v_code,auth.uid()) returning id into v_id;
 insert into public.challenge_members(challenge_id,user_id,role) values(v_id,auth.uid(),'owner');
 return query select v_id,v_code;
end; $$;

create or replace function public.join_challenge(p_code text)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_id uuid; v_count integer;
begin
 if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
 if exists(select 1 from public.challenge_members where user_id=auth.uid()) then raise exception 'Zaten bir odaya katılmışsın'; end if;
 select id into v_id from public.challenges where invite_code=upper(trim(p_code)) for update;
 if v_id is null then raise exception 'Davet kodu geçersiz'; end if;
 select count(*) into v_count from public.challenge_members where challenge_id=v_id;
 if v_count>=50 then raise exception 'Oda kapasitesi 50 kişi'; end if;
 insert into public.challenge_members(challenge_id,user_id,role) values(v_id,auth.uid(),'member');
 return v_id;
end; $$;

create or replace function public.submit_topic_report(p_challenge uuid,p_topic text,p_body text,p_duration_minutes integer default 0)
returns void language plpgsql security definer set search_path=public
as $$
declare v_order integer; v_first integer;
begin
 if auth.uid() is null or not public.is_challenge_member(p_challenge) then raise exception 'Odaya erişim yok'; end if;
 if char_length(trim(p_body))<1 or char_length(p_body)>5000 then raise exception 'Rapor 1-5000 karakter olmalı'; end if;
 if p_duration_minutes<0 or p_duration_minutes>1440 then raise exception 'Süre geçersiz'; end if;
 select sort_order into v_order from public.topic_catalog where topic_id=p_topic;
 if v_order is null then raise exception 'Konu bulunamadı'; end if;
 select min(c.sort_order) into v_first from public.topic_catalog c
 where not exists(select 1 from public.topic_progress p where p.challenge_id=p_challenge and p.user_id=auth.uid() and p.topic_id=c.topic_id and p.is_completed);
 if v_first is distinct from v_order then raise exception 'Konuları sırayla tamamlamalısın. Önce sıradaki konuyu bitir.'; end if;
 insert into public.topic_progress(challenge_id,user_id,topic_id,is_completed,completed_at)
 values(p_challenge,auth.uid(),p_topic,true,now())
 on conflict(challenge_id,user_id,topic_id) do update set is_completed=true,completed_at=coalesce(public.topic_progress.completed_at,now());
 insert into public.reports(challenge_id,user_id,topic_id,body,duration_minutes)
 values(p_challenge,auth.uid(),p_topic,trim(p_body),p_duration_minutes);
end; $$;

create or replace function public.record_test_attempt(p_challenge uuid,p_topic text,p_test_id text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_order integer; v_first integer; v_rows integer;
begin
 if auth.uid() is null or not public.is_challenge_member(p_challenge) then raise exception 'Odaya erişim yok'; end if;
 select sort_order into v_order from public.topic_catalog where topic_id=p_topic;
 if v_order is null then raise exception 'Konu bulunamadı'; end if;
 select min(c.sort_order) into v_first from public.topic_catalog c
 where not exists(select 1 from public.topic_progress p where p.challenge_id=p_challenge and p.user_id=auth.uid() and p.topic_id=c.topic_id and p.is_completed);
 if v_order>coalesce(v_first,v_order) then raise exception 'Önce sıradaki konuyu açmalısın.'; end if;
 insert into public.test_attempts(challenge_id,user_id,topic_id,test_id)
 values(p_challenge,auth.uid(),p_topic,p_test_id)
 on conflict(challenge_id,user_id,test_id) do nothing;
 get diagnostics v_rows = row_count;
 return v_rows=1;
end; $$;

alter table public.profiles enable row level security;
alter table public.challenges enable row level security;
alter table public.challenge_members enable row level security;
alter table public.topic_catalog enable row level security;
alter table public.topic_progress enable row level security;
alter table public.reports enable row level security;
alter table public.test_attempts enable row level security;

drop policy if exists "profile room members read" on public.profiles;
create policy "profile room members read" on public.profiles for select to authenticated using(
 id=auth.uid() or exists(select 1 from public.challenge_members mine join public.challenge_members theirs on mine.challenge_id=theirs.challenge_id where mine.user_id=auth.uid() and theirs.user_id=profiles.id)
);
drop policy if exists "profile owner insert" on public.profiles;
create policy "profile owner insert" on public.profiles for insert to authenticated with check(id=auth.uid());
drop policy if exists "profile owner update" on public.profiles;
create policy "profile owner update" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());

drop policy if exists "members read challenge" on public.challenges;
create policy "members read challenge" on public.challenges for select to authenticated using(public.is_challenge_member(id));
drop policy if exists "members see pair" on public.challenge_members;
create policy "members see room" on public.challenge_members for select to authenticated using(public.is_challenge_member(challenge_id));
drop policy if exists "catalog readable" on public.topic_catalog;
create policy "catalog readable" on public.topic_catalog for select to authenticated using(true);
drop policy if exists "room progress visible" on public.topic_progress;
create policy "room progress visible" on public.topic_progress for select to authenticated using(public.is_challenge_member(challenge_id));
drop policy if exists "room reports visible" on public.reports;
create policy "room reports visible" on public.reports for select to authenticated using(public.is_challenge_member(challenge_id));
drop policy if exists "room tests visible" on public.test_attempts;
create policy "room tests visible" on public.test_attempts for select to authenticated using(public.is_challenge_member(challenge_id));

grant execute on function public.create_challenge(text) to authenticated;
grant execute on function public.join_challenge(text) to authenticated;
grant execute on function public.submit_topic_report(uuid,text,text,integer) to authenticated;
grant execute on function public.record_test_attempt(uuid,text,text) to authenticated;
grant select,insert,update on public.profiles to authenticated;
grant select on public.challenges,public.challenge_members,public.topic_catalog,public.topic_progress,public.reports,public.test_attempts to authenticated;

-- Enable Supabase Realtime for live profile/progress/report/test updates.
do $$ begin
 alter publication supabase_realtime add table public.topic_progress;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.reports;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin
 alter publication supabase_realtime add table public.test_attempts;
exception when duplicate_object then null; when undefined_object then null; end $$;

-- Avatar image storage (public read, per-user write).
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('avatars','avatars',true,2097152,array['image/png','image/jpeg','image/webp']) on conflict(id) do update set public=true,file_size_limit=2097152,allowed_mime_types=array['image/png','image/jpeg','image/webp'];
drop policy if exists "avatar files public read" on storage.objects;
create policy "avatar files public read" on storage.objects for select using(bucket_id='avatars');
drop policy if exists "users upload own avatar" on storage.objects;
create policy "users upload own avatar" on storage.objects for insert to authenticated with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "users update own avatar" on storage.objects;
create policy "users update own avatar" on storage.objects for update to authenticated using(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text) with check(bucket_id='avatars' and (storage.foldername(name))[1]=auth.uid()::text);


-- Test catalog: only server-registered PDFs can award test points.
create table if not exists public.test_catalog(
 test_id text primary key,
 topic_id text not null references public.topic_catalog(topic_id) on delete cascade,
 title text not null,
 provider text,
 pdf_path text not null,
 answer_key_path text,
 created_at timestamptz not null default now()
);
alter table public.test_catalog enable row level security;
drop policy if exists "test catalog readable" on public.test_catalog;
create policy "test catalog readable" on public.test_catalog for select to authenticated using(true);
grant select on public.test_catalog to authenticated;
do $$ begin
 alter table public.test_attempts
 add constraint test_attempts_test_id_fkey foreign key(test_id) references public.test_catalog(test_id);
exception when duplicate_object then null; end $$;

create or replace function public.record_test_attempt(p_challenge uuid,p_topic text,p_test_id text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_order integer; v_first integer; v_rows integer;
begin
 if auth.uid() is null or not public.is_challenge_member(p_challenge) then raise exception 'Odaya erişim yok'; end if;
 select c.sort_order into v_order
 from public.topic_catalog c join public.test_catalog t on t.topic_id=c.topic_id
 where c.topic_id=p_topic and t.test_id=p_test_id;
 if v_order is null then raise exception 'Bu konu için kayıtlı test bulunamadı'; end if;
 select min(c.sort_order) into v_first from public.topic_catalog c
 where not exists(select 1 from public.topic_progress p where p.challenge_id=p_challenge and p.user_id=auth.uid() and p.topic_id=c.topic_id and p.is_completed);
 if v_order>coalesce(v_first,v_order) then raise exception 'Önce sıradaki konuyu açmalısın.'; end if;
 insert into public.test_attempts(challenge_id,user_id,topic_id,test_id)
 values(p_challenge,auth.uid(),p_topic,p_test_id)
 on conflict(challenge_id,user_id,test_id) do nothing;
 get diagnostics v_rows = row_count;
 return v_rows=1;
end; $$;

-- Keep auth checks efficient in profile row-level security policies.
drop policy if exists "profile room members read" on public.profiles;
create policy "profile room members read" on public.profiles for select to authenticated using(
 (id=(select auth.uid())) or exists(
   select 1 from public.challenge_members mine
   join public.challenge_members theirs on mine.challenge_id=theirs.challenge_id
   where mine.user_id=(select auth.uid()) and theirs.user_id=profiles.id
 )
);
drop policy if exists "profile owner insert" on public.profiles;
create policy "profile owner insert" on public.profiles for insert to authenticated with check(id=(select auth.uid()));
drop policy if exists "profile owner update" on public.profiles;
create policy "profile owner update" on public.profiles for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));

-- Make all application RPCs callable only by authenticated sessions.
revoke all on function public.is_challenge_member(uuid) from public, anon;
revoke all on function public.create_challenge(text) from public, anon;
revoke all on function public.join_challenge(text) from public, anon;
revoke all on function public.submit_topic_report(uuid,text,text,integer) from public, anon;
revoke all on function public.record_test_attempt(uuid,text,text) from public, anon;
grant execute on function public.is_challenge_member(uuid) to authenticated;
grant execute on function public.create_challenge(text) to authenticated;
grant execute on function public.join_challenge(text) to authenticated;
grant execute on function public.submit_topic_report(uuid,text,text,integer) to authenticated;
grant execute on function public.record_test_attempt(uuid,text,text) to authenticated;
do $$ begin
 if to_regprocedure('public.rls_auto_enable()') is not null then
  execute 'revoke all on function public.rls_auto_enable() from public, anon, authenticated';
 end if;
end $$;

-- Enable live updates for all data the client subscribes to.
do $$ begin alter publication supabase_realtime add table public.topic_progress;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.reports;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.test_attempts;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.challenge_members;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin alter publication supabase_realtime add table public.profiles;
exception when duplicate_object then null; when undefined_object then null; end $$;


-- Keep the membership helper outside the exposed Data API schema.
create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;
create or replace function private.is_challenge_member(p_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.challenge_members where challenge_id=p_id and user_id=auth.uid()); $$;
revoke all on function private.is_challenge_member(uuid) from public, anon;
grant execute on function private.is_challenge_member(uuid) to authenticated;
drop policy if exists "members read challenge" on public.challenges;
create policy "members read challenge" on public.challenges for select to authenticated using(private.is_challenge_member(id));
drop policy if exists "members see room" on public.challenge_members;
create policy "members see room" on public.challenge_members for select to authenticated using(private.is_challenge_member(challenge_id));
drop policy if exists "room progress visible" on public.topic_progress;
create policy "room progress visible" on public.topic_progress for select to authenticated using(private.is_challenge_member(challenge_id));
drop policy if exists "room reports visible" on public.reports;
create policy "room reports visible" on public.reports for select to authenticated using(private.is_challenge_member(challenge_id));
drop policy if exists "room tests visible" on public.test_attempts;
create policy "room tests visible" on public.test_attempts for select to authenticated using(private.is_challenge_member(challenge_id));
create or replace function public.submit_topic_report(p_challenge uuid,p_topic text,p_body text,p_duration_minutes integer default 0)
returns void language plpgsql security definer set search_path=public
as $$
declare v_order integer; v_first integer;
begin
 if auth.uid() is null or not private.is_challenge_member(p_challenge) then raise exception 'Odaya erişim yok'; end if;
 if char_length(trim(p_body))<1 or char_length(p_body)>5000 then raise exception 'Rapor 1-5000 karakter olmalı'; end if;
 if p_duration_minutes<0 or p_duration_minutes>1440 then raise exception 'Süre geçersiz'; end if;
 select sort_order into v_order from public.topic_catalog where topic_id=p_topic;
 if v_order is null then raise exception 'Konu bulunamadı'; end if;
 select min(c.sort_order) into v_first from public.topic_catalog c
 where not exists(select 1 from public.topic_progress p where p.challenge_id=p_challenge and p.user_id=auth.uid() and p.topic_id=c.topic_id and p.is_completed);
 if v_first is distinct from v_order then raise exception 'Konuları sırayla tamamlamalısın. Önce sıradaki konuyu bitir.'; end if;
 insert into public.topic_progress(challenge_id,user_id,topic_id,is_completed,completed_at)
 values(p_challenge,auth.uid(),p_topic,true,now())
 on conflict(challenge_id,user_id,topic_id) do update set is_completed=true,completed_at=coalesce(public.topic_progress.completed_at,now());
 insert into public.reports(challenge_id,user_id,topic_id,body,duration_minutes)
 values(p_challenge,auth.uid(),p_topic,trim(p_body),p_duration_minutes);
end; $$;
create or replace function public.record_test_attempt(p_challenge uuid,p_topic text,p_test_id text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_order integer; v_first integer; v_rows integer;
begin
 if auth.uid() is null or not private.is_challenge_member(p_challenge) then raise exception 'Odaya erişim yok'; end if;
 select c.sort_order into v_order from public.topic_catalog c join public.test_catalog t on t.topic_id=c.topic_id
 where c.topic_id=p_topic and t.test_id=p_test_id;
 if v_order is null then raise exception 'Bu konu için kayıtlı test bulunamadı'; end if;
 select min(c.sort_order) into v_first from public.topic_catalog c
 where not exists(select 1 from public.topic_progress p where p.challenge_id=p_challenge and p.user_id=auth.uid() and p.topic_id=c.topic_id and p.is_completed);
 if v_order>coalesce(v_first,v_order) then raise exception 'Önce sıradaki konuyu açmalısın.'; end if;
 insert into public.test_attempts(challenge_id,user_id,topic_id,test_id)
 values(p_challenge,auth.uid(),p_topic,p_test_id)
 on conflict(challenge_id,user_id,test_id) do nothing;
 get diagnostics v_rows = row_count;
 return v_rows=1;
end; $$;
revoke all on function public.submit_topic_report(uuid,text,text,integer) from public, anon;
revoke all on function public.record_test_attempt(uuid,text,text) from public, anon;
grant execute on function public.submit_topic_report(uuid,text,text,integer) to authenticated;
grant execute on function public.record_test_attempt(uuid,text,text) to authenticated;
drop function if exists public.is_challenge_member(uuid);


-- Kar Topu Sistemi / Aşama 1: private weekly goals.
-- YKS Challenge / Kar Topu Sistemi / Aşama 1
-- Private weekly topic goals. Applied to the hosted Supabase project on 2026-12-14.

create table if not exists public.weekly_goals (
  user_id uuid not null references auth.users(id) on delete cascade,
  week_start date not null,
  target_topics smallint not null default 5
    check (target_topics between 1 and 30),
  created_at timestamptz not null default now(),
  primary key (user_id, week_start),
  constraint weekly_goals_monday_check
    check (extract(isodow from week_start) = 1)
);

alter table public.weekly_goals enable row level security;

drop policy if exists "weekly goals owner read" on public.weekly_goals;
create policy "weekly goals owner read"
  on public.weekly_goals for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "weekly goals owner insert" on public.weekly_goals;
create policy "weekly goals owner insert"
  on public.weekly_goals for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "weekly goals owner update" on public.weekly_goals;
create policy "weekly goals owner update"
  on public.weekly_goals for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

grant select, insert, update on public.weekly_goals to authenticated;

do $$
begin
  alter publication supabase_realtime add table public.weekly_goals;
exception
  when duplicate_object then null;
  when undefined_object then null;
end
$$;
