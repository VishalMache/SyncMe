-- Base tables. Every statement is a no-op on a project that already has them.
create table if not exists public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  google_uid text not null,
  email text not null,
  display_name text not null,
  avatar_url text,
  phone text,
  bio text,
  fcm_token text,
  fcm_token_updated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  avatar_url text,
  owner_id uuid not null references public.users(id),
  invite_code text,
  invite_link_token text,
  max_members int not null default 50,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.group_members (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  role text not null default 'member',
  joined_at timestamptz not null default now()
);

create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  created_by uuid not null references public.users(id),
  name text not null,
  description text,
  room_code text,
  room_link_token text,
  status text not null default 'pending',
  start_immediately boolean not null default false,
  started_at timestamptz,
  ended_at timestamptz,
  max_members int not null default 50,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.room_members (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  left_at timestamptz
);

create table if not exists public.room_messages (
  id uuid primary key,
  room_id uuid not null references public.rooms(id) on delete cascade,
  sender_id uuid not null references public.users(id) on delete cascade,
  sender_name text,
  content text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.shared_pins (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  creator_id uuid not null references public.users(id) on delete cascade,
  type text not null,
  label text not null,
  note text,
  latitude double precision not null,
  longitude double precision not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.sos_events (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  triggered_by uuid not null references public.users(id) on delete cascade,
  latitude double precision,
  longitude double precision,
  triggered_at timestamptz not null default now(),
  is_cancelled boolean not null default false,
  cancelled_at timestamptz,
  notified_count int not null default 0
);
