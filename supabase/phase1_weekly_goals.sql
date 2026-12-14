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
