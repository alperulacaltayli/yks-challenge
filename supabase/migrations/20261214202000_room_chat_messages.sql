create table if not exists public.challenge_messages (
  id uuid primary key default gen_random_uuid(),
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists challenge_messages_room_created_idx on public.challenge_messages(challenge_id, created_at desc);
alter table public.challenge_messages enable row level security;
revoke all on table public.challenge_messages from anon, authenticated;
grant select, insert on table public.challenge_messages to authenticated;
create policy "Room members read room messages" on public.challenge_messages for select to authenticated
using (exists (select 1 from public.challenge_members cm where cm.challenge_id=challenge_messages.challenge_id and cm.user_id=(select auth.uid())));
create policy "Room members send their own messages" on public.challenge_messages for insert to authenticated
with check (user_id=(select auth.uid()) and char_length(trim(body)) between 1 and 2000 and exists (select 1 from public.challenge_members cm where cm.challenge_id=challenge_messages.challenge_id and cm.user_id=(select auth.uid())));
do $$ begin if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='challenge_messages') then alter publication supabase_realtime add table public.challenge_messages; end if; end $$;