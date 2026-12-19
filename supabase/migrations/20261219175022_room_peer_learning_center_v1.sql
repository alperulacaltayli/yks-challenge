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
