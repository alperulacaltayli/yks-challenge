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
