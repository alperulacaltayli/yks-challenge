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
 v_ok:=regexp_replace(lower(trim(p_answer)),'[[:space:][:punct:]]','','g') =
       regexp_replace(lower(trim(v_key)),'[[:space:][:punct:]]','','g');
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
