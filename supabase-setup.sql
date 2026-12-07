-- Tapkhata: run this once in Supabase -> SQL Editor -> New query -> Run.
-- Safe to run more than once.

create table if not exists public.expenses (
  id text primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  amount numeric not null,
  cat text not null,
  note text default '',
  date bigint not null,
  credit boolean default false,
  rec boolean default false,
  deleted boolean default false,
  updated_at bigint not null default (extract(epoch from now()) * 1000)::bigint
);

-- server-side timestamp so devices can ask "what changed since I last synced?"
alter table public.expenses add column if not exists server_ts timestamptz not null default now();
create index if not exists expenses_user_ts on public.expenses (user_id, server_ts);

create or replace function public.set_server_ts() returns trigger
language plpgsql as $$
begin
  new.server_ts := now();
  return new;
end $$;

drop trigger if exists expenses_server_ts on public.expenses;
create trigger expenses_server_ts before insert or update on public.expenses
  for each row execute function public.set_server_ts();

-- each person can only see and change their own rows
alter table public.expenses enable row level security;
drop policy if exists "own rows only" on public.expenses;
create policy "own rows only" on public.expenses
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Ratings and comments sent from the app (one per user; you can read them in Table Editor -> feedback)
create table if not exists public.feedback (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  stars int not null check (stars between 1 and 5),
  comment text default '',
  version text,
  updated_at timestamptz not null default now()
);
alter table public.feedback enable row level security;
drop policy if exists "own feedback" on public.feedback;
create policy "own feedback" on public.feedback
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
