alter table public.profiles add column if not exists nickname text not null default '' check(char_length(nickname)<=28);
