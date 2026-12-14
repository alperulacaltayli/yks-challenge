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
