-- EconPlay — Supabase schema
-- Run this once in Supabase → SQL Editor → New query → paste → Run.
-- It is safe to run again: every statement checks before creating.
--
-- What it makes:
--   profiles        one row per account: nickname, coins, XP, streak, badges
--   game_sessions   one row per finished game (uploaded from the phone)
--   get_leaderboard top players by XP, nicknames only
--   delete_my_account lets a player delete their own account (Google Play rule)
-- Row-level security (RLS) means each player can only read and change their
-- own rows, even though the app ships with the public "anon" key.

-- ───────────────────────────── profiles ─────────────────────────────
create table if not exists public.profiles (
  id                uuid primary key references auth.users (id) on delete cascade,
  nickname          text not null check (char_length(nickname) between 1 and 20),
  coins             integer not null default 0 check (coins >= 0),
  xp                integer not null default 0 check (xp >= 0),
  streak            integer not null default 0 check (streak >= 0),
  last_daily_claim  date,
  achievements      text[] not null default '{}',
  games_won         text[] not null default '{}',
  games_finished    integer not null default 0 check (games_finished >= 0),
  hard_wins         integer not null default 0 check (hard_wins >= 0),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "profiles: read own" on public.profiles;
create policy "profiles: read own" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);

drop policy if exists "profiles: insert own" on public.profiles;
create policy "profiles: insert own" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);

drop policy if exists "profiles: update own" on public.profiles;
create policy "profiles: update own" on public.profiles
  for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- Keep updated_at fresh on every change.
create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists profiles_touch_updated_at on public.profiles;
create trigger profiles_touch_updated_at
  before update on public.profiles
  for each row execute function public.touch_updated_at();

-- When someone signs up, create their profile using the nickname the app
-- sent in the sign-up metadata.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, nickname)
  values (
    new.id,
    left(coalesce(nullif(trim(new.raw_user_meta_data ->> 'nickname'), ''), split_part(new.email, '@', 1), 'Player'), 20)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ─────────────────────────── game_sessions ───────────────────────────
create table if not exists public.game_sessions (
  id            text primary key,                -- same uuid as the phone's SQLite session
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  game_id       text not null,
  difficulty    text not null check (difficulty in ('easy', 'normal', 'hard')),
  seed          bigint not null,
  outcome       text not null check (outcome in ('win', 'lose')),
  score         real not null,
  turns_played  integer not null default 0,
  coins_earned  integer not null default 0,
  ended_at      timestamptz not null,
  created_at    timestamptz not null default now()
);

-- Added Dec 2026: how close to the best possible play the game was (0–100),
-- from the "Optimized answer" tab. Safe to run on a table that already exists.
alter table public.game_sessions add column if not exists optimality real
  check (optimality is null or (optimality >= 0 and optimality <= 100));

create index if not exists game_sessions_user_idx on public.game_sessions (user_id, game_id);

alter table public.game_sessions enable row level security;

drop policy if exists "sessions: read own" on public.game_sessions;
create policy "sessions: read own" on public.game_sessions
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "sessions: insert own" on public.game_sessions;
create policy "sessions: insert own" on public.game_sessions
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "sessions: update own" on public.game_sessions;
create policy "sessions: update own" on public.game_sessions
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- ─────────────────────────── leaderboard ───────────────────────────
-- Profiles are private (RLS above), so the leaderboard is a function that
-- returns ONLY nickname, XP and number of games won — never emails or ids.
create or replace function public.get_leaderboard(max_rows integer default 20)
returns table (nickname text, xp integer, games_won_count integer, is_me boolean)
language sql stable security definer set search_path = '' as $$
  select p.nickname,
         p.xp,
         coalesce(array_length(p.games_won, 1), 0) as games_won_count,
         p.id = auth.uid() as is_me
  from public.profiles p
  order by p.xp desc, p.created_at asc
  limit least(greatest(max_rows, 1), 100);
$$;

revoke all on function public.get_leaderboard(integer) from public, anon;
grant execute on function public.get_leaderboard(integer) to authenticated;

-- ─────────────────────────── delete my account ───────────────────────────
-- Google Play requires apps with accounts to let players delete them.
-- The app calls this from Settings → Delete account. It deletes the signed-in
-- player's login; their profile and game sessions are deleted with it
-- (both tables use "on delete cascade"). A player can only delete THEMSELVES.
create or replace function public.delete_my_account()
returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid();
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
