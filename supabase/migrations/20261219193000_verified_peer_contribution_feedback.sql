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


-- Aggregate contribution totals without truncating room history.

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
