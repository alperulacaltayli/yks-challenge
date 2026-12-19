-- YKS Challenge multi-user schema. Run the complete file in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles(
 id uuid primary key references auth.users(id) on delete cascade,
 username text not null check(char_length(trim(username)) between 2 and 24),
 avatar_color text not null default '#9eaf7d',
 avatar_url text,
 created_at timestamptz not null default now()
);
alter table public.profiles add column if not exists nickname text not null default '' check(char_length(nickname)<=28);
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


-- Phase 2: Bilgi Paslaşması adaptive peer quiz.
-- YKS Challenge / Phase 2: adaptive peer quiz
create table if not exists public.quiz_games (
 id uuid primary key default gen_random_uuid(),
 challenge_id uuid not null references public.challenges(id) on delete cascade,
 created_by uuid not null references auth.users(id),
 status text not null default 'collecting' check (status in ('collecting','answering','review','finished')),
 created_at timestamptz not null default now(),
 started_at timestamptz,
 finished_at timestamptz
);
create index if not exists quiz_games_room_created_idx on public.quiz_games(challenge_id, created_at desc);

create table if not exists public.quiz_game_members (
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 joined_at timestamptz not null default now(),
 primary key(game_id,user_id)
);

create table if not exists public.quiz_questions (
 id uuid primary key default gen_random_uuid(),
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 author_id uuid not null references auth.users(id),
 target_user_id uuid not null references auth.users(id),
 prompt text not null check (char_length(trim(prompt)) between 5 and 2000),
 topic_id text not null references public.topic_catalog(topic_id),
 difficulty text not null default 'medium' check (difficulty in ('easy','medium','hard')),
 created_at timestamptz not null default now(),
 unique(game_id,author_id),
 check(author_id <> target_user_id)
);
create index if not exists quiz_questions_game_idx on public.quiz_questions(game_id);

-- Answer keys are isolated from the question table and readable only by their author.
create table if not exists public.quiz_answer_keys (
 question_id uuid primary key references public.quiz_questions(id) on delete cascade,
 author_id uuid not null references auth.users(id),
 correct_answer text not null check (char_length(trim(correct_answer)) between 1 and 1000),
 explanation text not null check (char_length(trim(explanation)) between 1 and 4000),
 created_at timestamptz not null default now()
);

create table if not exists public.quiz_assignments (
 id uuid primary key default gen_random_uuid(),
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 question_id uuid not null references public.quiz_questions(id) on delete cascade,
 answerer_id uuid not null references auth.users(id),
 round_no smallint not null check (round_no in (1,2)),
 answer_text text,
 is_correct boolean,
 submitted_at timestamptz,
 points_awarded smallint not null default 0 check(points_awarded in (0,10)),
 unique(question_id,answerer_id),
 unique(question_id,round_no)
);
create index if not exists quiz_assignments_game_idx on public.quiz_assignments(game_id,answerer_id);

create table if not exists public.quiz_reveals (
 question_id uuid primary key references public.quiz_questions(id) on delete cascade,
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 correct_answer text not null,
 explanation text not null,
 revealed_at timestamptz not null default now()
);

create table if not exists public.quiz_learning_reports (
 game_id uuid not null references public.quiz_games(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 learned text not null check(char_length(trim(learned)) between 1 and 2000),
 difficult_topic_id text references public.topic_catalog(topic_id),
 created_at timestamptz not null default now(),
 primary key(game_id,user_id)
);

create table if not exists public.quiz_topic_mastery (
 challenge_id uuid not null references public.challenges(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 topic_id text not null references public.topic_catalog(topic_id),
 attempts integer not null default 0,
 correct_count integer not null default 0,
 incorrect_count integer not null default 0,
 consecutive_correct integer not null default 0,
 needs_review boolean not null default false,
 last_game_id uuid references public.quiz_games(id) on delete set null,
 updated_at timestamptz not null default now(),
 primary key(challenge_id,user_id,topic_id),
 check(attempts = correct_count + incorrect_count)
);
create index if not exists quiz_mastery_room_topic_idx on public.quiz_topic_mastery(challenge_id,topic_id,needs_review);

create or replace function public.is_quiz_game_member(p_game_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select exists (
  select 1 from public.quiz_game_members
  where game_id=p_game_id and user_id=(select auth.uid())
 );
$$;
revoke all on function public.is_quiz_game_member(uuid) from public, anon;
grant execute on function public.is_quiz_game_member(uuid) to authenticated;

create or replace function public.create_quiz_game(p_challenge uuid)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_game uuid; v_count integer;
begin
 if auth.uid() is null or not exists(select 1 from public.challenge_members where challenge_id=p_challenge and user_id=auth.uid()) then raise exception 'Odaya erişim yok'; end if;
 select count(*) into v_count from public.challenge_members where challenge_id=p_challenge;
 if v_count<3 then raise exception 'Bilgi Paslaşması için en az 3 katılımcı gerekli'; end if;
 if exists(select 1 from public.quiz_games where challenge_id=p_challenge and status in ('collecting','answering','review')) then
  raise exception 'Bu odada tamamlanmamış bir oyun zaten var';
 end if;
 insert into public.quiz_games(challenge_id,created_by) values(p_challenge,auth.uid()) returning id into v_game;
 insert into public.quiz_game_members(game_id,user_id)
 select v_game,user_id from public.challenge_members where challenge_id=p_challenge;
 return v_game;
end;
$$;

create or replace function public.submit_quiz_question(
 p_game uuid,p_target_user uuid,p_prompt text,p_answer text,p_explanation text,p_topic text,p_difficulty text default 'medium'
) returns uuid language plpgsql security definer set search_path=public
as $$
declare v_question uuid; v_challenge uuid;
begin
 if auth.uid() is null or not public.is_quiz_game_member(p_game) then raise exception 'Oyun katılımcısı değilsin'; end if;
 select challenge_id into v_challenge from public.quiz_games where id=p_game and status='collecting' for update;
 if v_challenge is null then raise exception 'Oyun soru toplama aşamasında değil'; end if;
 if p_target_user=auth.uid() or not exists(select 1 from public.quiz_game_members where game_id=p_game and user_id=p_target_user) then
  raise exception 'Sorunun hedefi başka bir oyun katılımcısı olmalı';
 end if;
 if char_length(trim(p_prompt)) not between 5 and 2000 or char_length(trim(p_answer)) not between 1 and 1000 or char_length(trim(p_explanation)) not between 1 and 4000 then
  raise exception 'Soru, cevap veya açıklama uzunluğu geçersiz';
 end if;
 if p_difficulty not in ('easy','medium','hard') then raise exception 'Zorluk seviyesi geçersiz'; end if;
 if not exists(select 1 from public.topic_catalog where topic_id=p_topic) then raise exception 'Konu bulunamadı'; end if;
 insert into public.quiz_questions(game_id,author_id,target_user_id,prompt,topic_id,difficulty)
 values(p_game,auth.uid(),p_target_user,p_prompt,p_topic,p_difficulty) returning id into v_question;
 insert into public.quiz_answer_keys(question_id,author_id,correct_answer,explanation)
 values(v_question,auth.uid(),trim(p_answer),trim(p_explanation));
 return v_question;
end;
$$;

create or replace function public.start_quiz_game(p_game uuid)
returns integer language plpgsql security definer set search_path=public
as $$
declare
 v_challenge uuid; v_members uuid[]; v_n integer; v_q record; v_author_idx integer;
 v_first_idx integer; v_second_idx integer; v_i integer; v_j integer;
 v_load integer[]; v_total integer;
begin
 if auth.uid() is null or not public.is_quiz_game_member(p_game) then raise exception 'Oyun katılımcısı değilsin'; end if;
 select challenge_id into v_challenge from public.quiz_games where id=p_game and status='collecting' and created_by=auth.uid() for update;
 if v_challenge is null then raise exception 'Oyunu yalnızca oluşturan kişi başlatabilir'; end if;
 select array_agg(user_id order by random()) into v_members from public.quiz_game_members where game_id=p_game;
 v_n:=coalesce(array_length(v_members,1),0);
 if v_n<3 then raise exception 'En az 3 katılımcı gerekli'; end if;
 if (select count(*) from public.quiz_questions where game_id=p_game)<>v_n then
  raise exception 'Her katılımcı bir soru hazırlamadan oyun başlayamaz';
 end if;
 v_load:=array_fill(0,array[v_n]);
 for v_q in select id,author_id,target_user_id from public.quiz_questions where game_id=p_game order by random() loop
  v_author_idx:=array_position(v_members,v_q.author_id);
  v_first_idx:=array_position(v_members,v_q.target_user_id);
  if v_first_idx is null or v_first_idx=v_author_idx then
   select i into v_first_idx from generate_series(1,v_n) i
   where i<>v_author_idx order by v_load[i],random() limit 1;
  end if;
  v_load[v_first_idx]:=v_load[v_first_idx]+1;
  select i into v_second_idx from generate_series(1,v_n) i
   where i<>v_author_idx and i<>v_first_idx
   order by v_load[i],random() limit 1;
  v_load[v_second_idx]:=v_load[v_second_idx]+1;
  insert into public.quiz_assignments(game_id,question_id,answerer_id,round_no)
  values(p_game,v_q.id,v_members[v_first_idx],1),(p_game,v_q.id,v_members[v_second_idx],2);
 end loop;
 update public.quiz_games set status='answering',started_at=now() where id=p_game;
 select count(*) into v_total from public.quiz_assignments where game_id=p_game;
 return v_total;
end;
$$;

create or replace function public.submit_quiz_answer(p_assignment uuid,p_answer text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_game uuid; v_question uuid; v_topic text; v_challenge uuid; v_key text; v_ok boolean; v_total integer; v_done integer;
begin
 if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
 if char_length(trim(p_answer)) not between 1 and 1000 then raise exception 'Cevap 1-1000 karakter olmalı'; end if;
 select game_id into v_game from public.quiz_assignments
 where id=p_assignment and answerer_id=auth.uid();
 if v_game is null then raise exception 'Bu soruya cevap gönderemezsin'; end if;
 perform 1 from public.quiz_games where id=v_game and status='answering' for update;
 select a.game_id,a.question_id,q.topic_id,g.challenge_id,k.correct_answer
 into v_game,v_question,v_topic,v_challenge,v_key
 from public.quiz_assignments a
 join public.quiz_questions q on q.id=a.question_id
 join public.quiz_games g on g.id=a.game_id
 join public.quiz_answer_keys k on k.question_id=q.id
 where a.id=p_assignment and a.answerer_id=auth.uid() and a.submitted_at is null and g.status='answering'
 for update of a;
 if v_question is null then raise exception 'Bu soruya cevap gönderemezsin'; end if;
 v_ok:=regexp_replace(lower(trim(p_answer)),'[[:space:]]','','g') =
       regexp_replace(lower(trim(v_key)),'[[:space:]]','','g');
 update public.quiz_assignments set answer_text=trim(p_answer),is_correct=v_ok,
 points_awarded=case when v_ok then 10 else 0 end,submitted_at=now()
 where id=p_assignment;
 insert into public.quiz_topic_mastery(challenge_id,user_id,topic_id,attempts,correct_count,incorrect_count,consecutive_correct,needs_review,last_game_id,updated_at)
 values(v_challenge,auth.uid(),v_topic,1,case when v_ok then 1 else 0 end,case when v_ok then 0 else 1 end,case when v_ok then 1 else 0 end,not v_ok,v_game,now())
 on conflict(challenge_id,user_id,topic_id) do update set
 attempts=public.quiz_topic_mastery.attempts+1,
 correct_count=public.quiz_topic_mastery.correct_count+excluded.correct_count,
 incorrect_count=public.quiz_topic_mastery.incorrect_count+excluded.incorrect_count,
 consecutive_correct=case when excluded.consecutive_correct=1 then public.quiz_topic_mastery.consecutive_correct+1 else 0 end,
 needs_review=case when excluded.needs_review then true
   when public.quiz_topic_mastery.consecutive_correct+1>=2 then false
   else public.quiz_topic_mastery.needs_review end,
 last_game_id=excluded.last_game_id,updated_at=now();
 select count(*),count(*) filter(where submitted_at is not null) into v_total,v_done from public.quiz_assignments where game_id=v_game;
 if v_total=v_done then
  insert into public.quiz_reveals(question_id,game_id,correct_answer,explanation)
  select q.id,v_game,k.correct_answer,k.explanation from public.quiz_questions q
  join public.quiz_answer_keys k on k.question_id=q.id where q.game_id=v_game
  on conflict(question_id) do nothing;
  update public.quiz_games set status='review' where id=v_game;
 end if;
 return v_ok;
end;
$$;

create or replace function public.submit_quiz_learning_report(p_game uuid,p_learned text,p_difficult_topic text default null)
returns void language plpgsql security definer set search_path=public
as $$
declare v_challenge uuid; v_members integer; v_reports integer;
begin
 if auth.uid() is null or not public.is_quiz_game_member(p_game) then raise exception 'Oyun katılımcısı değilsin'; end if;
 select challenge_id into v_challenge from public.quiz_games where id=p_game and status='review' for update;
 if v_challenge is null then raise exception 'Oyun rapor aşamasında değil'; end if;
 if char_length(trim(p_learned)) not between 1 and 2000 then raise exception 'Öğrenme raporu 1-2000 karakter olmalı'; end if;
 if p_difficult_topic is not null and not exists(select 1 from public.topic_catalog where topic_id=p_difficult_topic) then raise exception 'Konu bulunamadı'; end if;
 insert into public.quiz_learning_reports(game_id,user_id,learned,difficult_topic_id)
 values(p_game,auth.uid(),trim(p_learned),p_difficult_topic)
 on conflict(game_id,user_id) do update set learned=excluded.learned,difficult_topic_id=excluded.difficult_topic_id,created_at=now();
 select count(*) into v_members from public.quiz_game_members where game_id=p_game;
 select count(*) into v_reports from public.quiz_learning_reports where game_id=p_game;
 if v_members=v_reports then update public.quiz_games set status='finished',finished_at=now() where id=p_game; end if;
end;
$$;

alter table public.quiz_games enable row level security;
alter table public.quiz_game_members enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.quiz_answer_keys enable row level security;
alter table public.quiz_assignments enable row level security;
alter table public.quiz_reveals enable row level security;
alter table public.quiz_learning_reports enable row level security;
alter table public.quiz_topic_mastery enable row level security;

create policy "quiz games visible to room members" on public.quiz_games for select to authenticated using(exists(select 1 from public.challenge_members cm where cm.challenge_id=quiz_games.challenge_id and cm.user_id=(select auth.uid())));
create policy "quiz game roster visible" on public.quiz_game_members for select to authenticated using(public.is_quiz_game_member(game_id));
create policy "quiz questions visible to game members" on public.quiz_questions for select to authenticated using(public.is_quiz_game_member(game_id));
create policy "quiz answer keys author only" on public.quiz_answer_keys for select to authenticated using(author_id=(select auth.uid()));
create policy "quiz assignments visible after reveal" on public.quiz_assignments for select to authenticated using(
 public.is_quiz_game_member(game_id) and exists(select 1 from public.quiz_games g where g.id=quiz_assignments.game_id and g.status in ('review','finished'))
);
create policy "quiz reveals visible to game members" on public.quiz_reveals for select to authenticated using(public.is_quiz_game_member(game_id));
create policy "quiz learning reports owner only" on public.quiz_learning_reports for select to authenticated using(user_id=(select auth.uid()));
create policy "quiz mastery visible to room members" on public.quiz_topic_mastery for select to authenticated using(exists(select 1 from public.challenge_members cm where cm.challenge_id=quiz_topic_mastery.challenge_id and cm.user_id=(select auth.uid())));

revoke all on public.quiz_games,public.quiz_game_members,public.quiz_questions,public.quiz_answer_keys,public.quiz_assignments,public.quiz_reveals,public.quiz_learning_reports,public.quiz_topic_mastery from anon,authenticated;
grant select on public.quiz_games,public.quiz_game_members,public.quiz_questions,public.quiz_assignments,public.quiz_reveals,public.quiz_topic_mastery to authenticated;
grant select on public.quiz_answer_keys to authenticated;
grant select on public.quiz_learning_reports to authenticated;

revoke all on function public.create_quiz_game(uuid) from public,anon;
revoke all on function public.submit_quiz_question(uuid,uuid,text,text,text,text,text) from public,anon;
revoke all on function public.start_quiz_game(uuid) from public,anon;
revoke all on function public.submit_quiz_answer(uuid,text) from public,anon;
revoke all on function public.submit_quiz_learning_report(uuid,text,text) from public,anon;
grant execute on function public.create_quiz_game(uuid) to authenticated;
grant execute on function public.submit_quiz_question(uuid,uuid,text,text,text,text,text) to authenticated;
grant execute on function public.start_quiz_game(uuid) to authenticated;
grant execute on function public.submit_quiz_answer(uuid,text) to authenticated;
grant execute on function public.submit_quiz_learning_report(uuid,text,text) to authenticated;

do $$ begin
 alter publication supabase_realtime add table public.quiz_games;
 alter publication supabase_realtime add table public.quiz_questions;
 alter publication supabase_realtime add table public.quiz_assignments;
 alter publication supabase_realtime add table public.quiz_reveals;
 alter publication supabase_realtime add table public.quiz_topic_mastery;
exception when duplicate_object then null; when undefined_object then null; end $$;


-- Quiz assignment visibility: players see their own pending questions only.
drop policy if exists "quiz assignments visible after reveal" on public.quiz_assignments;
create policy "quiz assignments own until reveal" on public.quiz_assignments
for select to authenticated
using (
 public.is_quiz_game_member(game_id)
 and (
  answerer_id=(select auth.uid())
  or exists(select 1 from public.quiz_games g where g.id=quiz_assignments.game_id and g.status in ('review','finished'))
 )
);


-- Answer normalization patch: whitespace-insensitive, punctuation-preserving.
create or replace function public.submit_quiz_answer(p_assignment uuid,p_answer text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_game uuid; v_question uuid; v_topic text; v_challenge uuid; v_key text; v_ok boolean; v_total integer; v_done integer;
begin
 if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
 if char_length(trim(p_answer)) not between 1 and 1000 then raise exception 'Cevap 1-1000 karakter olmalı'; end if;
 select game_id into v_game from public.quiz_assignments where id=p_assignment and answerer_id=auth.uid();
 if v_game is null then raise exception 'Bu soruya cevap gönderemezsin'; end if;
 perform 1 from public.quiz_games where id=v_game and status='answering' for update;
 select a.game_id,a.question_id,q.topic_id,g.challenge_id,k.correct_answer
 into v_game,v_question,v_topic,v_challenge,v_key
 from public.quiz_assignments a
 join public.quiz_questions q on q.id=a.question_id
 join public.quiz_games g on g.id=a.game_id
 join public.quiz_answer_keys k on k.question_id=q.id
 where a.id=p_assignment and a.answerer_id=auth.uid() and a.submitted_at is null and g.status='answering'
 for update of a;
 if v_question is null then raise exception 'Bu soruya cevap gönderemezsin'; end if;
 v_ok:=regexp_replace(lower(trim(p_answer)),'[[:space:]]','','g') =
       regexp_replace(lower(trim(v_key)),'[[:space:]]','','g');
 update public.quiz_assignments set answer_text=trim(p_answer),is_correct=v_ok,
 points_awarded=case when v_ok then 10 else 0 end,submitted_at=now()
 where id=p_assignment;
 insert into public.quiz_topic_mastery(challenge_id,user_id,topic_id,attempts,correct_count,incorrect_count,consecutive_correct,needs_review,last_game_id,updated_at)
 values(v_challenge,auth.uid(),v_topic,1,case when v_ok then 1 else 0 end,case when v_ok then 0 else 1 end,case when v_ok then 1 else 0 end,not v_ok,v_game,now())
 on conflict(challenge_id,user_id,topic_id) do update set
 attempts=public.quiz_topic_mastery.attempts+1,
 correct_count=public.quiz_topic_mastery.correct_count+excluded.correct_count,
 incorrect_count=public.quiz_topic_mastery.incorrect_count+excluded.incorrect_count,
 consecutive_correct=case when excluded.consecutive_correct=1 then public.quiz_topic_mastery.consecutive_correct+1 else 0 end,
 needs_review=case when excluded.needs_review then true
   when public.quiz_topic_mastery.consecutive_correct+1>=2 then false
   else public.quiz_topic_mastery.needs_review end,
 last_game_id=excluded.last_game_id,updated_at=now();
 select count(*),count(*) filter(where submitted_at is not null) into v_total,v_done from public.quiz_assignments where game_id=v_game;
 if v_total=v_done then
  insert into public.quiz_reveals(question_id,game_id,correct_answer,explanation)
  select q.id,v_game,k.correct_answer,k.explanation from public.quiz_questions q
  join public.quiz_answer_keys k on k.question_id=q.id where q.game_id=v_game
  on conflict(question_id) do nothing;
  update public.quiz_games set status='review' where id=v_game;
 end if;
 return v_ok;
end;
$$;
revoke all on function public.submit_quiz_answer(uuid,text) from public,anon;
grant execute on function public.submit_quiz_answer(uuid,text) to authenticated;


-- Phase 2 security hardening: private SECURITY DEFINER logic with public invoker wrappers.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create or replace function private.is_quiz_game_member(p_game_id uuid)
returns boolean language sql stable security definer set search_path=public
as $$
 select exists (
  select 1 from public.quiz_game_members
  where game_id=p_game_id and user_id=(select auth.uid())
 );
$$;
create or replace function private.create_quiz_game(p_challenge uuid)
returns uuid language plpgsql security definer set search_path=public
as $$
declare v_game uuid; v_count integer;
begin
 if auth.uid() is null or not exists(select 1 from public.challenge_members where challenge_id=p_challenge and user_id=auth.uid()) then raise exception 'Odaya erişim yok'; end if;
 select count(*) into v_count from public.challenge_members where challenge_id=p_challenge;
 if v_count<3 then raise exception 'Bilgi Paslaşması için en az 3 katılımcı gerekli'; end if;
 if exists(select 1 from public.quiz_games where challenge_id=p_challenge and status in ('collecting','answering','review')) then
  raise exception 'Bu odada tamamlanmamış bir oyun zaten var';
 end if;
 insert into public.quiz_games(challenge_id,created_by) values(p_challenge,auth.uid()) returning id into v_game;
 insert into public.quiz_game_members(game_id,user_id)
 select v_game,user_id from public.challenge_members where challenge_id=p_challenge;
 return v_game;
end;
$$;
create or replace function private.submit_quiz_question(
 p_game uuid,p_target_user uuid,p_prompt text,p_answer text,p_explanation text,p_topic text,p_difficulty text default 'medium'
) returns uuid language plpgsql security definer set search_path=public
as $$
declare v_question uuid; v_challenge uuid;
begin
 if auth.uid() is null or not private.is_quiz_game_member(p_game) then raise exception 'Oyun katılımcısı değilsin'; end if;
 select challenge_id into v_challenge from public.quiz_games where id=p_game and status='collecting' for update;
 if v_challenge is null then raise exception 'Oyun soru toplama aşamasında değil'; end if;
 if p_target_user=auth.uid() or not exists(select 1 from public.quiz_game_members where game_id=p_game and user_id=p_target_user) then
  raise exception 'Sorunun hedefi başka bir oyun katılımcısı olmalı';
 end if;
 if char_length(trim(p_prompt)) not between 5 and 2000 or char_length(trim(p_answer)) not between 1 and 1000 or char_length(trim(p_explanation)) not between 1 and 4000 then
  raise exception 'Soru, cevap veya açıklama uzunluğu geçersiz';
 end if;
 if p_difficulty not in ('easy','medium','hard') then raise exception 'Zorluk seviyesi geçersiz'; end if;
 if not exists(select 1 from public.topic_catalog where topic_id=p_topic) then raise exception 'Konu bulunamadı'; end if;
 insert into public.quiz_questions(game_id,author_id,target_user_id,prompt,topic_id,difficulty)
 values(p_game,auth.uid(),p_target_user,p_prompt,p_topic,p_difficulty) returning id into v_question;
 insert into public.quiz_answer_keys(question_id,author_id,correct_answer,explanation)
 values(v_question,auth.uid(),trim(p_answer),trim(p_explanation));
 return v_question;
end;
$$;
create or replace function private.start_quiz_game(p_game uuid)
returns integer language plpgsql security definer set search_path=public
as $$
declare
 v_challenge uuid; v_members uuid[]; v_n integer; v_q record; v_author_idx integer;
 v_first_idx integer; v_second_idx integer; v_i integer; v_j integer;
 v_load integer[]; v_total integer;
begin
 if auth.uid() is null or not private.is_quiz_game_member(p_game) then raise exception 'Oyun katılımcısı değilsin'; end if;
 select challenge_id into v_challenge from public.quiz_games where id=p_game and status='collecting' and created_by=auth.uid() for update;
 if v_challenge is null then raise exception 'Oyunu yalnızca oluşturan kişi başlatabilir'; end if;
 select array_agg(user_id order by random()) into v_members from public.quiz_game_members where game_id=p_game;
 v_n:=coalesce(array_length(v_members,1),0);
 if v_n<3 then raise exception 'En az 3 katılımcı gerekli'; end if;
 if (select count(*) from public.quiz_questions where game_id=p_game)<>v_n then
  raise exception 'Her katılımcı bir soru hazırlamadan oyun başlayamaz';
 end if;
 v_load:=array_fill(0,array[v_n]);
 for v_q in select id,author_id,target_user_id from public.quiz_questions where game_id=p_game order by random() loop
  v_author_idx:=array_position(v_members,v_q.author_id);
  v_first_idx:=array_position(v_members,v_q.target_user_id);
  if v_first_idx is null or v_first_idx=v_author_idx then
   select i into v_first_idx from generate_series(1,v_n) i
   where i<>v_author_idx order by v_load[i],random() limit 1;
  end if;
  v_load[v_first_idx]:=v_load[v_first_idx]+1;
  select i into v_second_idx from generate_series(1,v_n) i
   where i<>v_author_idx and i<>v_first_idx
   order by v_load[i],random() limit 1;
  v_load[v_second_idx]:=v_load[v_second_idx]+1;
  insert into public.quiz_assignments(game_id,question_id,answerer_id,round_no)
  values(p_game,v_q.id,v_members[v_first_idx],1),(p_game,v_q.id,v_members[v_second_idx],2);
 end loop;
 update public.quiz_games set status='answering',started_at=now() where id=p_game;
 select count(*) into v_total from public.quiz_assignments where game_id=p_game;
 return v_total;
end;
$$;
create or replace function private.submit_quiz_answer(p_assignment uuid,p_answer text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare v_game uuid; v_question uuid; v_topic text; v_challenge uuid; v_key text; v_ok boolean; v_total integer; v_done integer;
begin
 if auth.uid() is null then raise exception 'Oturum gerekli'; end if;
 if char_length(trim(p_answer)) not between 1 and 1000 then raise exception 'Cevap 1-1000 karakter olmalı'; end if;
 select game_id into v_game from public.quiz_assignments where id=p_assignment and answerer_id=auth.uid();
 if v_game is null then raise exception 'Bu soruya cevap gönderemezsin'; end if;
 perform 1 from public.quiz_games where id=v_game and status='answering' for update;
 select a.game_id,a.question_id,q.topic_id,g.challenge_id,k.correct_answer
 into v_game,v_question,v_topic,v_challenge,v_key
 from public.quiz_assignments a
 join public.quiz_questions q on q.id=a.question_id
 join public.quiz_games g on g.id=a.game_id
 join public.quiz_answer_keys k on k.question_id=q.id
 where a.id=p_assignment and a.answerer_id=auth.uid() and a.submitted_at is null and g.status='answering'
 for update of a;
 if v_question is null then raise exception 'Bu soruya cevap gönderemezsin'; end if;
 v_ok:=regexp_replace(lower(trim(p_answer)),'[[:space:]]','','g') =
       regexp_replace(lower(trim(v_key)),'[[:space:]]','','g');
 update public.quiz_assignments set answer_text=trim(p_answer),is_correct=v_ok,
 points_awarded=case when v_ok then 10 else 0 end,submitted_at=now()
 where id=p_assignment;
 insert into public.quiz_topic_mastery(challenge_id,user_id,topic_id,attempts,correct_count,incorrect_count,consecutive_correct,needs_review,last_game_id,updated_at)
 values(v_challenge,auth.uid(),v_topic,1,case when v_ok then 1 else 0 end,case when v_ok then 0 else 1 end,case when v_ok then 1 else 0 end,not v_ok,v_game,now())
 on conflict(challenge_id,user_id,topic_id) do update set
 attempts=public.quiz_topic_mastery.attempts+1,
 correct_count=public.quiz_topic_mastery.correct_count+excluded.correct_count,
 incorrect_count=public.quiz_topic_mastery.incorrect_count+excluded.incorrect_count,
 consecutive_correct=case when excluded.consecutive_correct=1 then public.quiz_topic_mastery.consecutive_correct+1 else 0 end,
 needs_review=case when excluded.needs_review then true
   when public.quiz_topic_mastery.consecutive_correct+1>=2 then false
   else public.quiz_topic_mastery.needs_review end,
 last_game_id=excluded.last_game_id,updated_at=now();
 select count(*),count(*) filter(where submitted_at is not null) into v_total,v_done from public.quiz_assignments where game_id=v_game;
 if v_total=v_done then
  insert into public.quiz_reveals(question_id,game_id,correct_answer,explanation)
  select q.id,v_game,k.correct_answer,k.explanation from public.quiz_questions q
  join public.quiz_answer_keys k on k.question_id=q.id where q.game_id=v_game
  on conflict(question_id) do nothing;
  update public.quiz_games set status='review' where id=v_game;
 end if;
 return v_ok;
end;
$$;
create or replace function private.submit_quiz_learning_report(p_game uuid,p_learned text,p_difficult_topic text default null)
returns void language plpgsql security definer set search_path=public
as $$
declare v_challenge uuid; v_members integer; v_reports integer;
begin
 if auth.uid() is null or not private.is_quiz_game_member(p_game) then raise exception 'Oyun katılımcısı değilsin'; end if;
 select challenge_id into v_challenge from public.quiz_games where id=p_game and status='review' for update;
 if v_challenge is null then raise exception 'Oyun rapor aşamasında değil'; end if;
 if char_length(trim(p_learned)) not between 1 and 2000 then raise exception 'Öğrenme raporu 1-2000 karakter olmalı'; end if;
 if p_difficult_topic is not null and not exists(select 1 from public.topic_catalog where topic_id=p_difficult_topic) then raise exception 'Konu bulunamadı'; end if;
 insert into public.quiz_learning_reports(game_id,user_id,learned,difficult_topic_id)
 values(p_game,auth.uid(),trim(p_learned),p_difficult_topic)
 on conflict(game_id,user_id) do update set learned=excluded.learned,difficult_topic_id=excluded.difficult_topic_id,created_at=now();
 select count(*) into v_members from public.quiz_game_members where game_id=p_game;
 select count(*) into v_reports from public.quiz_learning_reports where game_id=p_game;
 if v_members=v_reports then update public.quiz_games set status='finished',finished_at=now() where id=p_game; end if;
end;
$$;

grant execute on function private.is_quiz_game_member(uuid) to authenticated;
grant execute on function private.create_quiz_game(uuid) to authenticated;
grant execute on function private.submit_quiz_question(uuid,uuid,text,text,text,text,text) to authenticated;
grant execute on function private.start_quiz_game(uuid) to authenticated;
grant execute on function private.submit_quiz_answer(uuid,text) to authenticated;
grant execute on function private.submit_quiz_learning_report(uuid,text,text) to authenticated;

drop policy if exists "quiz game roster visible" on public.quiz_game_members;
create policy "quiz game roster visible" on public.quiz_game_members for select to authenticated using(private.is_quiz_game_member(game_id));
drop policy if exists "quiz questions visible to game members" on public.quiz_questions;
create policy "quiz questions visible to game members" on public.quiz_questions for select to authenticated using(private.is_quiz_game_member(game_id));
drop policy if exists "quiz assignments own until reveal" on public.quiz_assignments;
create policy "quiz assignments own until reveal" on public.quiz_assignments for select to authenticated using(private.is_quiz_game_member(game_id) and (answerer_id=(select auth.uid()) or exists(select 1 from public.quiz_games g where g.id=quiz_assignments.game_id and g.status in ('review','finished'))));
drop policy if exists "quiz reveals visible to game members" on public.quiz_reveals;
create policy "quiz reveals visible to game members" on public.quiz_reveals for select to authenticated using(private.is_quiz_game_member(game_id));

drop function if exists public.is_quiz_game_member(uuid);

create or replace function public.create_quiz_game(p_challenge uuid) returns uuid language sql security invoker set search_path=public as $$ select private.create_quiz_game(p_challenge); $$;
create or replace function public.submit_quiz_question(p_game uuid,p_target_user uuid,p_prompt text,p_answer text,p_explanation text,p_topic text,p_difficulty text default 'medium') returns uuid language sql security invoker set search_path=public as $$ select private.submit_quiz_question(p_game,p_target_user,p_prompt,p_answer,p_explanation,p_topic,p_difficulty); $$;
create or replace function public.start_quiz_game(p_game uuid) returns integer language sql security invoker set search_path=public as $$ select private.start_quiz_game(p_game); $$;
create or replace function public.submit_quiz_answer(p_assignment uuid,p_answer text) returns boolean language sql security invoker set search_path=public as $$ select private.submit_quiz_answer(p_assignment,p_answer); $$;
create or replace function public.submit_quiz_learning_report(p_game uuid,p_learned text,p_difficult_topic text default null) returns void language sql security invoker set search_path=public as $$ select private.submit_quiz_learning_report(p_game,p_learned,p_difficult_topic); $$;

revoke all on function public.create_quiz_game(uuid) from public,anon;
revoke all on function public.submit_quiz_question(uuid,uuid,text,text,text,text,text) from public,anon;
revoke all on function public.start_quiz_game(uuid) from public,anon;
revoke all on function public.submit_quiz_answer(uuid,text) from public,anon;
revoke all on function public.submit_quiz_learning_report(uuid,text,text) from public,anon;
grant execute on function public.create_quiz_game(uuid) to authenticated;
grant execute on function public.submit_quiz_question(uuid,uuid,text,text,text,text,text) to authenticated;
grant execute on function public.start_quiz_game(uuid) to authenticated;
grant execute on function public.submit_quiz_answer(uuid,text) to authenticated;
grant execute on function public.submit_quiz_learning_report(uuid,text,text) to authenticated;


-- ==============================
-- ODA İÇİ AKRAN ÖĞRENMESİ
-- ==============================

-- Peer learning center: help requests, teaching posts, replies and weekly commitments.
create table if not exists public.room_learning_posts (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  post_type text not null check (post_type in ('help','teach')),
  topic_id text not null references public.topic_catalog(topic_id),
  title text not null check (char_length(btrim(title)) between 5 and 120),
  body text not null check (char_length(btrim(body)) between 15 and 3000),
  status text not null default 'open' check (status in ('open','resolved')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  resolved_at timestamptz,
  constraint room_learning_posts_id_challenge_unique unique (id, challenge_id)
);
create index if not exists room_learning_posts_room_created_idx
  on public.room_learning_posts (challenge_id, created_at desc);
create index if not exists room_learning_posts_room_type_status_idx
  on public.room_learning_posts (challenge_id, post_type, status);

create table if not exists public.room_learning_replies (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null,
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now(),
  constraint room_learning_replies_post_room_fkey
    foreign key (post_id, challenge_id)
    references public.room_learning_posts(id, challenge_id)
    on delete cascade
);
create index if not exists room_learning_replies_room_created_idx
  on public.room_learning_replies (challenge_id, created_at);
create index if not exists room_learning_replies_post_created_idx
  on public.room_learning_replies (post_id, created_at);

create table if not exists public.room_weekly_commitments (
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  week_start date not null,
  goal_text text not null check (char_length(btrim(goal_text)) between 10 and 240),
  target_topics smallint not null default 3 check (target_topics between 1 and 15),
  target_days smallint not null default 4 check (target_days between 1 and 7),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (challenge_id, user_id, week_start),
  check (extract(isodow from week_start) = 1)
);
create index if not exists room_weekly_commitments_room_week_idx
  on public.room_weekly_commitments (challenge_id, week_start);

alter table public.room_learning_posts enable row level security;
alter table public.room_learning_replies enable row level security;
alter table public.room_weekly_commitments enable row level security;
revoke all on public.room_learning_posts from anon;
revoke all on public.room_learning_replies from anon;
revoke all on public.room_weekly_commitments from anon;
grant select, insert, update on public.room_learning_posts to authenticated;
grant select, insert on public.room_learning_replies to authenticated;
grant select, insert, update on public.room_weekly_commitments to authenticated;
grant all on public.room_learning_posts to service_role;
grant all on public.room_learning_replies to service_role;
grant all on public.room_weekly_commitments to service_role;

drop policy if exists "Room members read learning posts" on public.room_learning_posts;
create policy "Room members read learning posts"
  on public.room_learning_posts for select to authenticated
  using (private.is_challenge_member(challenge_id));
drop policy if exists "Members create their own learning posts" on public.room_learning_posts;
create policy "Members create their own learning posts"
  on public.room_learning_posts for insert to authenticated
  with check (author_id = (select auth.uid()) and private.is_challenge_member(challenge_id));
drop policy if exists "Authors update their own learning posts" on public.room_learning_posts;
create policy "Authors update their own learning posts"
  on public.room_learning_posts for update to authenticated
  using (author_id = (select auth.uid()) and private.is_challenge_member(challenge_id))
  with check (author_id = (select auth.uid()) and private.is_challenge_member(challenge_id));

drop policy if exists "Room members read learning replies" on public.room_learning_replies;
create policy "Room members read learning replies"
  on public.room_learning_replies for select to authenticated
  using (private.is_challenge_member(challenge_id));
drop policy if exists "Members reply to open room posts" on public.room_learning_replies;
create policy "Members reply to open room posts"
  on public.room_learning_replies for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and private.is_challenge_member(challenge_id)
    and exists (
      select 1 from public.room_learning_posts p
      where p.id = post_id and p.challenge_id = room_learning_replies.challenge_id and p.status = 'open'
    )
  );

drop policy if exists "Room members read weekly commitments" on public.room_weekly_commitments;
create policy "Room members read weekly commitments"
  on public.room_weekly_commitments for select to authenticated
  using (private.is_challenge_member(challenge_id));
drop policy if exists "Members create their own weekly commitments" on public.room_weekly_commitments;
create policy "Members create their own weekly commitments"
  on public.room_weekly_commitments for insert to authenticated
  with check (user_id = (select auth.uid()) and private.is_challenge_member(challenge_id));
drop policy if exists "Members update their own weekly commitments" on public.room_weekly_commitments;
create policy "Members update their own weekly commitments"
  on public.room_weekly_commitments for update to authenticated
  using (user_id = (select auth.uid()) and private.is_challenge_member(challenge_id))
  with check (user_id = (select auth.uid()) and private.is_challenge_member(challenge_id));

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_learning_posts') then
      alter publication supabase_realtime add table public.room_learning_posts;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_learning_replies') then
      alter publication supabase_realtime add table public.room_learning_replies;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_weekly_commitments') then
      alter publication supabase_realtime add table public.room_weekly_commitments;
    end if;
  end if;
end $$;


-- Cover foreign keys used by room learning center relations.
create index if not exists room_learning_posts_author_idx
  on public.room_learning_posts (author_id);
create index if not exists room_learning_posts_topic_idx
  on public.room_learning_posts (topic_id);
create index if not exists room_learning_replies_author_idx
  on public.room_learning_replies (author_id);
create index if not exists room_learning_replies_post_challenge_idx
  on public.room_learning_replies (post_id, challenge_id);
create index if not exists room_weekly_commitments_user_idx
  on public.room_weekly_commitments (user_id);


-- ==============================
-- DOĞRULANMIŞ AKRAN KATKISI
-- ==============================

-- Peer contribution validation: helpful answers, learned-from teaching posts, accepted solutions.
create unique index if not exists room_learning_replies_id_post_challenge_uidx
  on public.room_learning_replies (id, post_id, challenge_id);

create table if not exists public.room_learning_feedback (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  target_type text not null check (target_type in ('reply','post')),
  target_id uuid not null,
  feedback_type text not null check (feedback_type in ('helpful','learned')),
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint room_learning_feedback_unique unique
    (challenge_id, target_type, target_id, feedback_type, user_id)
);
create index if not exists room_learning_feedback_target_idx
  on public.room_learning_feedback (challenge_id, target_type, target_id, feedback_type);
create index if not exists room_learning_feedback_user_idx
  on public.room_learning_feedback (user_id, created_at desc);

create table if not exists public.room_learning_acceptances (
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  post_id uuid not null,
  reply_id uuid not null,
  accepted_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (challenge_id, post_id),
  constraint room_learning_acceptances_post_fk
    foreign key (post_id, challenge_id)
    references public.room_learning_posts(id, challenge_id) on delete cascade,
  constraint room_learning_acceptances_reply_fk
    foreign key (reply_id, post_id, challenge_id)
    references public.room_learning_replies(id, post_id, challenge_id) on delete cascade
);
create index if not exists room_learning_acceptances_reply_idx
  on public.room_learning_acceptances (reply_id);

create or replace function public.validate_room_learning_feedback()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_author uuid;
  v_challenge uuid;
  v_post_type text;
begin
  if new.user_id is distinct from auth.uid() then
    raise exception 'Feedback must belong to the current user';
  end if;
  if new.target_type = 'reply' and new.feedback_type = 'helpful' then
    select r.author_id, r.challenge_id into v_author, v_challenge
      from public.room_learning_replies r where r.id = new.target_id;
  elsif new.target_type = 'post' and new.feedback_type = 'learned' then
    select p.author_id, p.challenge_id, p.post_type into v_author, v_challenge, v_post_type
      from public.room_learning_posts p where p.id = new.target_id;
    if v_post_type is distinct from 'teach' then
      raise exception 'Learning feedback is only allowed on teaching posts';
    end if;
  else
    raise exception 'Feedback type does not match its target';
  end if;
  if v_author is null or v_challenge is distinct from new.challenge_id then
    raise exception 'Feedback target is not in this room';
  end if;
  if v_author = new.user_id then
    raise exception 'You cannot endorse your own contribution';
  end if;
  return new;
end;
$$;
drop trigger if exists room_learning_feedback_validate on public.room_learning_feedback;
create trigger room_learning_feedback_validate
before insert or update on public.room_learning_feedback
for each row execute function public.validate_room_learning_feedback();

create or replace function public.validate_room_learning_acceptance()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_post_author uuid;
  v_reply_author uuid;
begin
  if new.accepted_by is distinct from auth.uid() then
    raise exception 'Acceptance must belong to the current user';
  end if;
  select p.author_id into v_post_author
    from public.room_learning_posts p
    where p.id = new.post_id and p.challenge_id = new.challenge_id
      and p.post_type = 'help';
  if v_post_author is null or v_post_author <> new.accepted_by then
    raise exception 'Only the help requester can accept an answer';
  end if;
  select r.author_id into v_reply_author
    from public.room_learning_replies r
    where r.id = new.reply_id and r.post_id = new.post_id
      and r.challenge_id = new.challenge_id;
  if v_reply_author is null or v_reply_author = new.accepted_by then
    raise exception 'The selected answer is invalid';
  end if;
  return new;
end;
$$;
drop trigger if exists room_learning_acceptance_validate on public.room_learning_acceptances;
create trigger room_learning_acceptance_validate
before insert or update on public.room_learning_acceptances
for each row execute function public.validate_room_learning_acceptance();

alter table public.room_learning_feedback enable row level security;
alter table public.room_learning_acceptances enable row level security;
revoke all on public.room_learning_feedback from anon;
revoke all on public.room_learning_acceptances from anon;
grant select, insert, delete on public.room_learning_feedback to authenticated;
grant select, insert, delete on public.room_learning_acceptances to authenticated;
grant all on public.room_learning_feedback to service_role;
grant all on public.room_learning_acceptances to service_role;

drop policy if exists "Room members read learning feedback" on public.room_learning_feedback;
create policy "Room members read learning feedback"
  on public.room_learning_feedback for select to authenticated
  using (private.is_challenge_member(challenge_id));
drop policy if exists "Members endorse other room contributions" on public.room_learning_feedback;
create policy "Members endorse other room contributions"
  on public.room_learning_feedback for insert to authenticated
  with check (user_id = (select auth.uid()) and private.is_challenge_member(challenge_id));
drop policy if exists "Members remove their own endorsements" on public.room_learning_feedback;
create policy "Members remove their own endorsements"
  on public.room_learning_feedback for delete to authenticated
  using (user_id = (select auth.uid()) and private.is_challenge_member(challenge_id));

drop policy if exists "Room members read accepted answers" on public.room_learning_acceptances;
create policy "Room members read accepted answers"
  on public.room_learning_acceptances for select to authenticated
  using (private.is_challenge_member(challenge_id));
drop policy if exists "Help authors accept answers" on public.room_learning_acceptances;
create policy "Help authors accept answers"
  on public.room_learning_acceptances for insert to authenticated
  with check (accepted_by = (select auth.uid()) and private.is_challenge_member(challenge_id));
drop policy if exists "Help authors replace accepted answers" on public.room_learning_acceptances;
create policy "Help authors replace accepted answers"
  on public.room_learning_acceptances for delete to authenticated
  using (accepted_by = (select auth.uid()) and private.is_challenge_member(challenge_id));

create or replace function public.accept_room_learning_answer(
  p_challenge_id uuid, p_post_id uuid, p_reply_id uuid
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_author uuid;
  v_reply uuid;
  v_updated integer;
begin
  select p.author_id into v_author
    from public.room_learning_posts p
    where p.id = p_post_id and p.challenge_id = p_challenge_id
      and p.post_type = 'help';
  if v_author is null or v_author <> auth.uid() then
    raise exception 'Only the help requester can accept an answer';
  end if;
  select r.id into v_reply
    from public.room_learning_replies r
    where r.id = p_reply_id and r.post_id = p_post_id
      and r.challenge_id = p_challenge_id;
  if v_reply is null then
    raise exception 'The selected answer does not belong to this request';
  end if;
  delete from public.room_learning_acceptances
    where challenge_id = p_challenge_id and post_id = p_post_id;
  insert into public.room_learning_acceptances
    (challenge_id, post_id, reply_id, accepted_by)
  values (p_challenge_id, p_post_id, p_reply_id, auth.uid());
  update public.room_learning_posts
    set status = 'resolved', resolved_at = now(), updated_at = now()
    where id = p_post_id and challenge_id = p_challenge_id
      and author_id = auth.uid();
  get diagnostics v_updated = row_count;
  if v_updated = 0 then
    raise exception 'The request could not be marked as resolved';
  end if;
end;
$$;
revoke all on function public.accept_room_learning_answer(uuid,uuid,uuid) from public, anon;
grant execute on function public.accept_room_learning_answer(uuid,uuid,uuid) to authenticated;
revoke all on function public.validate_room_learning_feedback() from public, anon, authenticated;
revoke all on function public.validate_room_learning_acceptance() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_learning_feedback') then
      alter publication supabase_realtime add table public.room_learning_feedback;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_learning_acceptances') then
      alter publication supabase_realtime add table public.room_learning_acceptances;
    end if;
  end if;
end $$;


-- ==============================
-- KATKI ÖLÇÜMÜ / GÜVENLİ TOPLAM GÖRÜNÜMÜ
-- ==============================

create index if not exists room_learning_acceptances_accepted_by_idx
  on public.room_learning_acceptances (accepted_by);
create index if not exists room_learning_acceptances_post_challenge_idx
  on public.room_learning_acceptances (post_id, challenge_id);
create index if not exists room_learning_acceptances_reply_post_challenge_idx
  on public.room_learning_acceptances (reply_id, post_id, challenge_id);

create or replace view public.room_learning_contribution_totals
with (security_invoker = true)
as
  select r.challenge_id, r.author_id as user_id,
    count(f.id)::bigint as helpful_answers,
    0::bigint as accepted_answers,
    0::bigint as teaching_thanks
  from public.room_learning_replies r
  left join public.room_learning_feedback f
    on f.challenge_id = r.challenge_id and f.target_type = 'reply'
   and f.target_id = r.id and f.feedback_type = 'helpful'
  group by r.challenge_id, r.author_id
union all
  select r.challenge_id, r.author_id as user_id,
    0::bigint as helpful_answers,
    count(a.reply_id)::bigint as accepted_answers,
    0::bigint as teaching_thanks
  from public.room_learning_acceptances a
  join public.room_learning_replies r
    on r.id = a.reply_id and r.post_id = a.post_id and r.challenge_id = a.challenge_id
  group by r.challenge_id, r.author_id
union all
  select p.challenge_id, p.author_id as user_id,
    0::bigint as helpful_answers,
    0::bigint as accepted_answers,
    count(f.id)::bigint as teaching_thanks
  from public.room_learning_posts p
  left join public.room_learning_feedback f
    on f.challenge_id = p.challenge_id and f.target_type = 'post'
   and f.target_id = p.id and f.feedback_type = 'learned'
  where p.post_type = 'teach'
  group by p.challenge_id, p.author_id;

revoke all on public.room_learning_contribution_totals from anon;
grant select on public.room_learning_contribution_totals to authenticated;
