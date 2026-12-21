-- PEREKUP ONLINE: server-side player registry + device login audit
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run.

create table if not exists public.player_registry (
  id text primary key,
  nickname text not null,
  email text,
  balance bigint not null default 10000,
  cars_count integer not null default 0,
  source text not null default 'supabase_auth',
  device text,
  registered_at timestamptz not null default now(),
  last_seen timestamptz not null default now()
);

create table if not exists public.player_events (
  id bigserial primary key,
  event_type text not null,
  user_id text,
  nickname text not null,
  balance bigint not null default 0,
  details text,
  device text,
  created_at timestamptz not null default now()
);

alter table public.player_registry add column if not exists device text;
alter table public.player_events add column if not exists device text;
alter table public.player_registry enable row level security;
alter table public.player_events enable row level security;

-- Owner check is evaluated on the server, not in browser JavaScript.
create or replace function public.perekup_is_owner()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id::text = auth.uid()::text and p.role = 'OWNER'
  );
$$;
revoke all on function public.perekup_is_owner() from public;
grant execute on function public.perekup_is_owner() to authenticated;

-- Remove the old wide-open policies from the previous setup.
drop policy if exists "reg_read" on public.player_registry;
drop policy if exists "reg_upsert" on public.player_registry;
drop policy if exists "reg_update" on public.player_registry;
drop policy if exists "ev_read" on public.player_events;
drop policy if exists "ev_insert" on public.player_events;
drop policy if exists "perekup_registry_owner_read" on public.player_registry;
drop policy if exists "perekup_registry_self_insert" on public.player_registry;
drop policy if exists "perekup_registry_self_update" on public.player_registry;
drop policy if exists "perekup_events_owner_read" on public.player_events;
drop policy if exists "perekup_events_self_insert" on public.player_events;

create policy "perekup_registry_owner_read" on public.player_registry
for select to authenticated using (public.perekup_is_owner());
create policy "perekup_registry_self_insert" on public.player_registry
for insert to authenticated with check (id = auth.uid()::text);
create policy "perekup_registry_self_update" on public.player_registry
for update to authenticated using (id = auth.uid()::text)
with check (id = auth.uid()::text);
create policy "perekup_events_owner_read" on public.player_events
for select to authenticated using (public.perekup_is_owner());
create policy "perekup_events_self_insert" on public.player_events
for insert to authenticated with check (user_id = auth.uid()::text);

create index if not exists player_registry_last_seen_idx on public.player_registry(last_seen desc);
create index if not exists player_events_created_at_idx on public.player_events(created_at desc);

-- Every new Supabase Auth account is registered even if browser-side JS fails.
create or replace function public.perekup_handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_nickname text;
begin
  v_nickname := coalesce(nullif(new.raw_user_meta_data->>'nickname', ''), split_part(coalesce(new.email, 'Игрок'), '@', 1));
  insert into public.player_registry (id, nickname, email, source, registered_at, last_seen)
  values (new.id::text, v_nickname, new.email, 'supabase_auth', coalesce(new.created_at, now()), now())
  on conflict (id) do update set
    email = excluded.email,
    nickname = coalesce(nullif(public.player_registry.nickname, ''), excluded.nickname);

  if not exists (
    select 1 from public.player_events e
    where e.user_id = new.id::text and e.event_type = 'REGISTER'
  ) then
    insert into public.player_events (event_type, user_id, nickname, balance, details, created_at)
    values ('REGISTER', new.id::text, v_nickname, 10000, 'Регистрация через Supabase Auth', coalesce(new.created_at, now()));
  end if;
  return new;
end;
$$;

drop trigger if exists perekup_auth_user_created on auth.users;
create trigger perekup_auth_user_created
after insert on auth.users
for each row execute procedure public.perekup_handle_new_auth_user();

-- Backfill accounts that already exist in Supabase Auth (including the phone + PC accounts).
insert into public.player_registry (id, nickname, email, source, registered_at, last_seen)
select u.id::text,
       coalesce(nullif(u.raw_user_meta_data->>'nickname', ''), split_part(coalesce(u.email, 'Игрок'), '@', 1)),
       u.email, 'supabase_auth', coalesce(u.created_at, now()), coalesce(u.last_sign_in_at, u.created_at, now())
from auth.users u
on conflict (id) do update set
  email = excluded.email,
  nickname = coalesce(nullif(public.player_registry.nickname, ''), excluded.nickname),
  last_seen = greatest(public.player_registry.last_seen, excluded.last_seen);

insert into public.player_events (event_type, user_id, nickname, balance, details, created_at)
select 'REGISTER', u.id::text,
       coalesce(nullif(u.raw_user_meta_data->>'nickname', ''), split_part(coalesce(u.email, 'Игрок'), '@', 1)),
       10000, 'Существующий аккаунт: импорт из Supabase Auth', coalesce(u.created_at, now())
from auth.users u
where not exists (
  select 1 from public.player_events e
  where e.user_id = u.id::text and e.event_type = 'REGISTER'
);

-- Existing grant system (kept for the current admin panel).
create table if not exists public.player_grants (
  id bigserial primary key,
  target_id text,
  target_nick text not null,
  grant_type text not null,
  amount bigint default 0,
  payload jsonb default '{}'::jsonb,
  reason text,
  actor text default 'OWNER',
  claimed boolean default false,
  created_at timestamptz default now()
);
alter table public.player_grants enable row level security;
drop policy if exists "gr_read" on public.player_grants;
drop policy if exists "gr_insert" on public.player_grants;
drop policy if exists "gr_update" on public.player_grants;
create policy "gr_read" on public.player_grants
for select to authenticated using (public.perekup_is_owner());
create policy "gr_insert" on public.player_grants
for insert to authenticated with check (public.perekup_is_owner());
create policy "gr_update" on public.player_grants
for update to authenticated using (public.perekup_is_owner())
with check (public.perekup_is_owner());
