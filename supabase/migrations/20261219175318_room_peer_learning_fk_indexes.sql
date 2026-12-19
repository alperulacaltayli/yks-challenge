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
