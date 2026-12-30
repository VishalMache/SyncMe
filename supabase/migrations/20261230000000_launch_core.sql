-- SyncMe launch core. Safe to re-run.
--
-- Model: clients read through RLS and write through the RPCs below. The server
-- owns membership, codes, room status and SOS, and it is the only sender on the
-- private realtime topic `room:<room id>`.

begin;

create schema if not exists app_private;
revoke all on schema app_private from public;
grant usage on schema app_private to authenticated, service_role;

-- ── 1. Columns and tables ───────────────────────────────────────────────────

alter table public.rooms
  add column if not exists last_activity_at timestamptz not null default now(),
  add column if not exists mesh_key uuid not null default gen_random_uuid();

alter table public.sos_events
  add column if not exists notified_at timestamptz,
  add column if not exists cancelled_at timestamptz,
  add column if not exists notified_count int not null default 0;
alter table public.sos_events alter column latitude drop not null;
alter table public.sos_events alter column longitude drop not null;

create table if not exists public.room_messages (
  id uuid primary key,
  room_id uuid not null references public.rooms(id) on delete cascade,
  sender_id uuid not null references public.users(id) on delete cascade,
  sender_name text,
  content text not null,
  created_at timestamptz not null default now()
);
alter table public.room_messages
  add column if not exists push_sent_at timestamptz;
create index if not exists idx_room_messages_room
  on public.room_messages (room_id, created_at desc);

create table if not exists public.route_points (
  id uuid primary key,
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  lat double precision not null,
  lng double precision not null,
  accuracy double precision,
  sos boolean not null default false,
  recorded_at timestamptz not null
);
create index if not exists idx_route_points_room
  on public.route_points (room_id, user_id, recorded_at);
create index if not exists idx_route_points_recorded
  on public.route_points (recorded_at);

-- Last known position per member, so someone opening the map sees everyone
-- immediately. Deleted when the room ends.
create table if not exists public.member_positions (
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.users(id) on delete cascade,
  lat double precision,
  lng double precision,
  accuracy double precision,
  battery_pct int,
  is_paused boolean not null default false,
  is_sos boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (room_id, user_id)
);

create table if not exists public.device_tokens (
  token text primary key,
  user_id uuid not null references public.users(id) on delete cascade,
  updated_at timestamptz not null default now()
);
create index if not exists idx_device_tokens_user on public.device_tokens (user_id);

create table if not exists public.join_rate_limits (
  user_id uuid not null references auth.users(id) on delete cascade,
  attempted_at timestamptz not null default now(),
  action text not null
);
create index if not exists idx_join_rate_limits_user_action
  on public.join_rate_limits (user_id, action, attempted_at desc);

create index if not exists idx_rooms_group on public.rooms (group_id);
create index if not exists idx_shared_pins_room on public.shared_pins (room_id);
create index if not exists idx_sos_events_room on public.sos_events (room_id);

-- One membership row per person. Keep the newest if duplicates exist.
delete from public.group_members a using public.group_members b
 where a.group_id = b.group_id and a.user_id = b.user_id
   and (a.joined_at, a.id) < (b.joined_at, b.id);
delete from public.room_members a using public.room_members b
 where a.room_id = b.room_id and a.user_id = b.user_id
   and (a.joined_at, a.id) < (b.joined_at, b.id);
create unique index if not exists uq_group_members on public.group_members (group_id, user_id);
create unique index if not exists uq_room_members on public.room_members (room_id, user_id);
create index if not exists idx_group_members_user on public.group_members (user_id);
create index if not exists idx_room_members_user on public.room_members (user_id);

-- Move old JSON routes into rows. The derived id also removes double-saved points.
do $$
begin
  if to_regclass('public.route_logs') is not null then
    insert into public.route_points (id, room_id, user_id, lat, lng, sos, recorded_at)
    select md5(l.room_id::text || l.user_id::text || (p->>'ts'))::uuid,
           l.room_id, l.user_id, (p->>'lat')::float8, (p->>'lng')::float8,
           coalesce((p->>'sos')::boolean, false), (p->>'ts')::timestamptz
      from public.route_logs l
     cross join lateral jsonb_array_elements(l.path::jsonb) p
     where p->>'lat' is not null and p->>'lng' is not null and p->>'ts' is not null
    on conflict (id) do nothing;
  end if;
exception when others then
  raise warning 'Old route_logs were not migrated: %', sqlerrm;
end $$;

-- Push tokens move to a table that no client can read.
do $$
begin
  insert into public.device_tokens (token, user_id)
  select distinct on (fcm_token) fcm_token, id from public.users
   where fcm_token is not null order by fcm_token, updated_at desc
  on conflict (token) do nothing;
  update public.users set fcm_token = null where fcm_token is not null;
exception when undefined_column then null;
end $$;

-- ── 2. Remove old rules and functions ───────────────────────────────────────

do $$
declare r record;
begin
  for r in
    select schemaname, tablename, policyname from pg_policies
     where schemaname = 'public'
       and tablename in ('users','groups','group_members','rooms','room_members',
                         'room_messages','shared_pins','sos_events','route_logs',
                         'route_points','member_positions','device_tokens','join_rate_limits')
  loop
    execute format('drop policy %I on %I.%I', r.policyname, r.schemaname, r.tablename);
  end loop;

  for r in
    select p.oid::regprocedure as sig from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname in ('append_route_point','transition_room_status','generate_room_code',
                         'generate_group_invite','check_join_rate_limit')
  loop
    execute format('drop function %s', r.sig);
  end loop;
end $$;

-- ── 3. Private helpers ──────────────────────────────────────────────────────

create or replace function app_private.is_group_member(p_group uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.group_members
                  where group_id = p_group and user_id = auth.uid());
$$;

create or replace function app_private.is_room_member(p_room uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.room_members
                  where room_id = p_room and user_id = auth.uid() and left_at is null);
$$;

-- Past participants keep access to the room record and its history.
create or replace function app_private.can_access_room(p_room uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.room_members
                  where room_id = p_room and user_id = auth.uid())
      or exists (select 1 from public.rooms r
                   join public.group_members gm on gm.group_id = r.group_id
                  where r.id = p_room and gm.user_id = auth.uid());
$$;

create or replace function app_private.topic_room(p_topic text) returns uuid
language plpgsql immutable set search_path = '' as $$
begin
  if p_topic not like 'room:%' then return null; end if;
  return substring(p_topic from 6)::uuid;
exception when others then return null;
end $$;

create or replace function app_private.broadcast(p_room uuid, p_event text, p_payload jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform realtime.send(p_payload, p_event, 'room:' || p_room::text, true);
exception when others then
  -- A realtime problem must never lose the write that caused it.
  raise warning 'broadcast % failed: %', p_event, sqlerrm;
end $$;

-- 6 characters from a 32-letter alphabet without 0/O/1/I.
create or replace function app_private.random_code() returns text
language sql volatile set search_path = '' as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789',
                           get_byte(b.bytes, i) % 32 + 1, 1), '')
    from (select uuid_send(gen_random_uuid()) as bytes) b, generate_series(0, 5) i;
$$;

create or replace function app_private.new_group_code() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare v text;
begin
  loop
    v := app_private.random_code();
    exit when not exists (select 1 from public.groups where invite_code = v);
  end loop;
  return v;
end $$;

create or replace function app_private.new_room_code() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare v text;
begin
  loop
    v := app_private.random_code();
    exit when not exists (select 1 from public.rooms where room_code = v);
  end loop;
  return v;
end $$;

-- True when allowed. Callers must RETURN errors, not raise them: raising would
-- roll back the recorded attempt and disable the limit.
create or replace function app_private.allow_join_attempt(p_action text) returns boolean
language plpgsql volatile security definer set search_path = '' as $$
declare v_count int;
begin
  perform pg_advisory_xact_lock(hashtext('join:' || auth.uid()::text));
  delete from public.join_rate_limits where attempted_at < now() - interval '1 hour';
  select count(*) into v_count from public.join_rate_limits
   where user_id = auth.uid() and action = p_action
     and attempted_at > now() - interval '1 minute';
  if v_count >= 5 then return false; end if;
  insert into public.join_rate_limits (user_id, action) values (auth.uid(), p_action);
  return true;
end $$;

create or replace function app_private.end_room(p_room uuid) returns void
language plpgsql volatile security definer set search_path = '' as $$
begin
  update public.rooms set status = 'ended', ended_at = now(), updated_at = now()
   where id = p_room and status <> 'ended';
  delete from public.member_positions where room_id = p_room;
  update public.sos_events set is_cancelled = true, cancelled_at = now()
   where room_id = p_room and not is_cancelled;
end $$;

-- Rooms nobody uses, or that run longer than 7 days, end by themselves.
create or replace function app_private.end_stale_rooms() returns void
language plpgsql volatile security definer set search_path = '' as $$
declare r record;
begin
  for r in select id from public.rooms
            where status = 'active'
              and (last_activity_at < now() - interval '12 hours'
                   or coalesce(started_at, created_at) < now() - interval '7 days')
  loop
    perform app_private.end_room(r.id);
  end loop;
end $$;

create or replace function app_private.purge_old_routes() returns void
language sql volatile security definer set search_path = '' as $$
  delete from public.route_points where recorded_at < now() - interval '90 days';
$$;

create or replace function app_private.delete_room_data(p_room uuid) returns void
language plpgsql volatile security definer set search_path = '' as $$
begin
  delete from public.member_positions where room_id = p_room;
  delete from public.route_points where room_id = p_room;
  delete from public.room_messages where room_id = p_room;
  delete from public.shared_pins where room_id = p_room;
  delete from public.sos_events where room_id = p_room;
  if to_regclass('public.route_logs') is not null then
    execute 'delete from public.route_logs where room_id = $1' using p_room;
  end if;
  delete from public.room_members where room_id = p_room;
  delete from public.rooms where id = p_room;
end $$;

-- Hands a room to its longest-standing member, or ends it when nobody is left.
create or replace function app_private.hand_over_room(p_room uuid, p_from uuid) returns void
language plpgsql volatile security definer set search_path = '' as $$
declare v_next uuid;
begin
  select user_id into v_next from public.room_members
   where room_id = p_room and user_id <> p_from and left_at is null
   order by joined_at limit 1;
  if v_next is null then
    perform app_private.end_room(p_room);
  else
    update public.rooms set created_by = v_next, updated_at = now() where id = p_room;
  end if;
end $$;

create or replace function app_private.leave_room(p_room uuid, p_user uuid) returns void
language plpgsql volatile security definer set search_path = '' as $$
begin
  update public.room_members set left_at = now()
   where room_id = p_room and user_id = p_user and left_at is null;
  delete from public.member_positions where room_id = p_room and user_id = p_user;
  update public.sos_events set is_cancelled = true, cancelled_at = now()
   where room_id = p_room and triggered_by = p_user and not is_cancelled;
  if exists (select 1 from public.rooms
              where id = p_room and created_by = p_user and status <> 'ended') then
    perform app_private.hand_over_room(p_room, p_user);
  end if;
end $$;

-- ── 4. Broadcast triggers ───────────────────────────────────────────────────

create or replace function app_private.on_position() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_user record;
begin
  select display_name, avatar_url into v_user from public.users where id = new.user_id;
  perform app_private.broadcast(new.room_id, 'location_update', jsonb_build_object(
    'user_id', new.user_id, 'latitude', new.lat, 'longitude', new.lng,
    'accuracy', new.accuracy, 'battery_pct', new.battery_pct,
    'is_paused', new.is_paused, 'is_sos', new.is_sos, 'timestamp', new.updated_at,
    'display_name', v_user.display_name, 'avatar_url', v_user.avatar_url));
  return null;
end $$;

create or replace function app_private.on_room() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app_private.broadcast(new.id, 'room_changed', to_jsonb(new) - 'mesh_key');
  return null;
end $$;

create or replace function app_private.on_room_member() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app_private.broadcast(new.room_id, 'members_changed',
    jsonb_build_object('user_id', new.user_id, 'left', new.left_at is not null));
  return null;
end $$;

create or replace function app_private.on_message() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app_private.broadcast(new.room_id, 'chat_message', to_jsonb(new) - 'push_sent_at');
  return null;
end $$;

create or replace function app_private.on_pin() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform app_private.broadcast(new.room_id, 'pin_changed', jsonb_build_object('pin', to_jsonb(new)));
  return null;
end $$;

-- sos_events is the single truth for is_sos on a member's position.
create or replace function app_private.on_sos() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_active boolean;
begin
  select exists (select 1 from public.sos_events
                  where room_id = new.room_id and triggered_by = new.triggered_by
                    and not is_cancelled) into v_active;
  if v_active then
    insert into public.member_positions (room_id, user_id, lat, lng, is_sos)
    values (new.room_id, new.triggered_by, new.latitude, new.longitude, true)
    on conflict (room_id, user_id) do update
      set is_sos = true, updated_at = now(),
          lat = coalesce(excluded.lat, public.member_positions.lat),
          lng = coalesce(excluded.lng, public.member_positions.lng);
  else
    update public.member_positions set is_sos = false
     where room_id = new.room_id and user_id = new.triggered_by and is_sos;
  end if;
  return null;
end $$;

drop trigger if exists syncme_position on public.member_positions;
create trigger syncme_position after insert or update on public.member_positions
  for each row execute function app_private.on_position();
drop trigger if exists syncme_room on public.rooms;
create trigger syncme_room after update on public.rooms for each row
  when (old.status is distinct from new.status or old.name is distinct from new.name
        or old.created_by is distinct from new.created_by)
  execute function app_private.on_room();
drop trigger if exists syncme_room_member on public.room_members;
create trigger syncme_room_member after insert or update on public.room_members
  for each row execute function app_private.on_room_member();
drop trigger if exists syncme_message on public.room_messages;
create trigger syncme_message after insert on public.room_messages
  for each row execute function app_private.on_message();
drop trigger if exists syncme_pin on public.shared_pins;
create trigger syncme_pin after insert or update on public.shared_pins
  for each row execute function app_private.on_pin();
drop trigger if exists syncme_sos on public.sos_events;
create trigger syncme_sos after insert or update of is_cancelled on public.sos_events
  for each row execute function app_private.on_sos();

-- ── 5. Row level security ───────────────────────────────────────────────────

alter table public.users enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.rooms enable row level security;
alter table public.room_members enable row level security;
alter table public.room_messages enable row level security;
alter table public.shared_pins enable row level security;
alter table public.sos_events enable row level security;
alter table public.route_points enable row level security;
alter table public.member_positions enable row level security;
alter table public.device_tokens enable row level security;     -- no policy: server only
alter table public.join_rate_limits enable row level security;  -- no policy: server only
do $$ begin
  if to_regclass('public.route_logs') is not null then
    alter table public.route_logs enable row level security;    -- no policy: retired
  end if;
end $$;

-- Other people's names come from the member RPCs, never from this table.
create policy users_read_own on public.users for select to authenticated
  using (id = auth.uid());
create policy users_insert_own on public.users for insert to authenticated
  with check (id = auth.uid());
create policy users_update_own on public.users for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy groups_read on public.groups for select to authenticated
  using (app_private.is_group_member(id));
create policy groups_update_owner on public.groups for update to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy group_members_read on public.group_members for select to authenticated
  using (app_private.is_group_member(group_id));

create policy rooms_read on public.rooms for select to authenticated
  using (app_private.can_access_room(id));

create policy room_members_read on public.room_members for select to authenticated
  using (user_id = auth.uid() or app_private.can_access_room(room_id));

create policy room_messages_read on public.room_messages for select to authenticated
  using (app_private.is_room_member(room_id));

create policy shared_pins_read on public.shared_pins for select to authenticated
  using (app_private.is_room_member(room_id));

create policy sos_events_read on public.sos_events for select to authenticated
  using (app_private.is_room_member(room_id));

create policy member_positions_read on public.member_positions for select to authenticated
  using (app_private.is_room_member(room_id));

create policy route_points_read_own on public.route_points for select to authenticated
  using (user_id = auth.uid());

grant select, insert, update on public.users to authenticated;
grant select, update on public.groups to authenticated;
grant select on public.group_members, public.rooms, public.room_members,
  public.room_messages, public.shared_pins, public.sos_events,
  public.member_positions, public.route_points to authenticated;
grant all on public.device_tokens, public.route_points, public.member_positions,
  public.room_messages, public.sos_events, public.room_members to service_role;

-- Only current members may listen to a room. Nobody but the server may send.
drop policy if exists syncme_room_listen on realtime.messages;
create policy syncme_room_listen on realtime.messages for select to authenticated
  using (app_private.is_room_member(app_private.topic_room((select realtime.topic()))));

-- ── 6. Client RPCs ──────────────────────────────────────────────────────────
-- Expected problems come back as {"error": "<code>"}.

create or replace function public.create_group(p_name text, p_description text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_group public.groups;
begin
  if auth.uid() is null then return '{"error":"not_signed_in"}'; end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 80 then return '{"error":"invalid_name"}'; end if;
  insert into public.groups (name, description, owner_id, invite_code, max_members)
  values (trim(p_name), nullif(trim(p_description), ''), auth.uid(), app_private.new_group_code(), 50)
  returning * into v_group;
  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, auth.uid(), 'owner')
  on conflict (group_id, user_id) do nothing;
  return jsonb_build_object('group', to_jsonb(v_group));
end $$;

create or replace function public.group_invite(p_group_id uuid, p_rotate boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_group public.groups;
begin
  select * into v_group from public.groups where id = p_group_id for update;
  if v_group.id is null or not app_private.is_group_member(p_group_id) then
    return '{"error":"not_member"}';
  end if;
  if p_rotate and v_group.owner_id <> auth.uid() then return '{"error":"not_owner"}'; end if;
  if p_rotate or v_group.invite_code is null then
    update public.groups set invite_code = app_private.new_group_code(), updated_at = now()
     where id = p_group_id returning * into v_group;
  end if;
  return jsonb_build_object('invite_code', v_group.invite_code);
end $$;

create or replace function public.join_group(p_code text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_group public.groups; v_count int;
begin
  if auth.uid() is null then return '{"error":"not_signed_in"}'; end if;
  if not app_private.allow_join_attempt('group_join') then return '{"error":"too_many_attempts"}'; end if;
  select * into v_group from public.groups
   where invite_code = upper(trim(p_code)) limit 1 for update;
  if v_group.id is null then return '{"error":"invalid_code"}'; end if;
  if not app_private.is_group_member(v_group.id) then
    select count(*) into v_count from public.group_members where group_id = v_group.id;
    if v_count >= v_group.max_members then return '{"error":"full"}'; end if;
    insert into public.group_members (group_id, user_id, role)
    values (v_group.id, auth.uid(), 'member');
  end if;
  return jsonb_build_object('group', to_jsonb(v_group));
end $$;

create or replace function public.remove_group_member(p_group_id uuid, p_user_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_owner uuid; r record;
begin
  select owner_id into v_owner from public.groups where id = p_group_id;
  if v_owner is null then return '{"error":"not_found"}'; end if;
  if p_user_id = v_owner then return '{"error":"owner_cannot_leave"}'; end if;
  if auth.uid() is distinct from p_user_id and auth.uid() is distinct from v_owner then
    return '{"error":"not_owner"}';
  end if;
  for r in select rm.room_id from public.room_members rm
             join public.rooms ro on ro.id = rm.room_id
            where ro.group_id = p_group_id and rm.user_id = p_user_id
              and rm.left_at is null and ro.status <> 'ended'
  loop
    perform app_private.leave_room(r.room_id, p_user_id);
  end loop;
  delete from public.group_members where group_id = p_group_id and user_id = p_user_id;
  return '{"ok":true}';
end $$;

create or replace function public.delete_group(p_group_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r record;
begin
  if not exists (select 1 from public.groups where id = p_group_id and owner_id = auth.uid()) then
    return '{"error":"not_owner"}';
  end if;
  for r in select id from public.rooms where group_id = p_group_id loop
    perform app_private.end_room(r.id);
    perform app_private.delete_room_data(r.id);
  end loop;
  delete from public.group_members where group_id = p_group_id;
  delete from public.groups where id = p_group_id;
  return '{"ok":true}';
end $$;

create or replace function public.get_group_members(p_group_id uuid)
returns table (id uuid, group_id uuid, user_id uuid, role text, joined_at timestamptz,
               display_name text, avatar_url text, phone text)
language sql stable security definer set search_path = '' as $$
  select gm.id, gm.group_id, gm.user_id, gm.role::text, gm.joined_at,
         u.display_name, u.avatar_url, u.phone
    from public.group_members gm join public.users u on u.id = gm.user_id
   where gm.group_id = p_group_id and app_private.is_group_member(p_group_id)
   order by gm.joined_at;
$$;

create or replace function public.create_room(p_group_id uuid, p_name text,
  p_description text default null, p_start boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_room public.rooms;
begin
  if not app_private.is_group_member(p_group_id) then return '{"error":"not_member"}'; end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 80 then return '{"error":"invalid_name"}'; end if;
  insert into public.rooms (group_id, created_by, name, description, room_code, start_immediately)
  values (p_group_id, auth.uid(), trim(p_name), nullif(trim(p_description), ''),
          app_private.new_room_code(), p_start)
  returning * into v_room;
  insert into public.room_members (room_id, user_id) values (v_room.id, auth.uid())
  on conflict (room_id, user_id) do nothing;
  if p_start then
    update public.rooms set status = 'active', started_at = now(), last_activity_at = now()
     where id = v_room.id returning * into v_room;
  end if;
  return jsonb_build_object('room', to_jsonb(v_room));
end $$;

-- Join with a code, or by id when the caller is in the room's group.
create or replace function public.join_room(p_code text default null, p_room_id uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_room public.rooms; v_count int;
begin
  if auth.uid() is null then return '{"error":"not_signed_in"}'; end if;
  if p_room_id is not null then
    if not app_private.can_access_room(p_room_id) then return '{"error":"not_member"}'; end if;
    select * into v_room from public.rooms where id = p_room_id for update;
  else
    if not app_private.allow_join_attempt('room_join') then return '{"error":"too_many_attempts"}'; end if;
    select * into v_room from public.rooms
     where room_code = upper(trim(p_code)) limit 1 for update;
  end if;
  if v_room.id is null then return '{"error":"invalid_code"}'; end if;
  if v_room.status = 'ended' then return '{"error":"room_ended"}'; end if;
  if not app_private.is_room_member(v_room.id) then
    -- A past participant who is no longer in the group needs the code again.
    if p_room_id is not null and not app_private.is_group_member(v_room.group_id) then
      return '{"error":"not_member"}';
    end if;
    select count(*) into v_count from public.room_members
     where room_id = v_room.id and left_at is null;
    if v_count >= v_room.max_members then return '{"error":"full"}'; end if;
    insert into public.room_members (room_id, user_id) values (v_room.id, auth.uid())
    on conflict (room_id, user_id) do update set left_at = null;
  end if;
  return jsonb_build_object('room', to_jsonb(v_room));
end $$;

create or replace function public.leave_room(p_room_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform app_private.leave_room(p_room_id, auth.uid());
  return '{"ok":true}';
end $$;

create or replace function public.set_room_status(p_room_id uuid, p_status text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_room public.rooms;
begin
  select * into v_room from public.rooms where id = p_room_id for update;
  if v_room.id is null then return '{"error":"not_found"}'; end if;
  if auth.uid() is distinct from v_room.created_by and not exists (
    select 1 from public.groups where id = v_room.group_id and owner_id = auth.uid()) then
    return '{"error":"not_owner"}';
  end if;
  if p_status = 'active' and v_room.status = 'pending' then
    update public.rooms set status = 'active', started_at = now(),
           last_activity_at = now(), updated_at = now()
     where id = p_room_id returning * into v_room;
  elsif p_status = 'ended' and v_room.status <> 'ended' then
    -- Do not switch off somebody else's recent emergency.
    if exists (select 1 from public.sos_events
                where room_id = p_room_id and not is_cancelled
                  and triggered_by <> auth.uid() and triggered_at > now() - interval '2 hours') then
      return '{"error":"sos_active"}';
    end if;
    perform app_private.end_room(p_room_id);
    select * into v_room from public.rooms where id = p_room_id;
  elsif p_status is distinct from v_room.status::text then
    return '{"error":"invalid_transition"}';
  end if;
  return jsonb_build_object('room', to_jsonb(v_room));
end $$;

create or replace function public.delete_room(p_room_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.rooms r join public.groups g on g.id = r.group_id
                  where r.id = p_room_id and auth.uid() in (r.created_by, g.owner_id)) then
    return '{"error":"not_owner"}';
  end if;
  perform app_private.end_room(p_room_id);
  perform app_private.delete_room_data(p_room_id);
  return '{"ok":true}';
end $$;

create or replace function public.get_room_members(p_room_id uuid)
returns table (id uuid, room_id uuid, user_id uuid, joined_at timestamptz, left_at timestamptz,
               display_name text, avatar_url text, phone text)
language sql stable security definer set search_path = '' as $$
  select rm.id, rm.room_id, rm.user_id, rm.joined_at, rm.left_at,
         u.display_name, u.avatar_url,
         case when app_private.is_room_member(p_room_id) then u.phone end
    from public.room_members rm join public.users u on u.id = rm.user_id
   where rm.room_id = p_room_id and app_private.can_access_room(p_room_id)
   order by rm.joined_at;
$$;

-- The one call the tracker makes. Points are idempotent by id, so a retry after
-- a lost reply cannot duplicate the route. Points recorded before the room ended
-- (or before the member left) are still accepted afterwards.
create or replace function public.report_location(p_room_id uuid,
  p_points jsonb default '[]', p_live jsonb default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_room public.rooms; v_member public.room_members; v_paused boolean;
begin
  if jsonb_array_length(p_points) > 500 then raise exception 'too many points'; end if;
  select * into v_room from public.rooms where id = p_room_id;
  select * into v_member from public.room_members
   where room_id = p_room_id and user_id = auth.uid();
  if v_room.id is null or v_member.id is null then return '{"status":"not_member"}'; end if;

  insert into public.route_points (id, room_id, user_id, lat, lng, accuracy, sos, recorded_at)
  select x.id, p_room_id, auth.uid(), x.lat, x.lng, x.accuracy, coalesce(x.sos, false), x.ts
    from jsonb_to_recordset(p_points)
         as x(id uuid, lat float8, lng float8, accuracy float8, sos boolean, ts timestamptz)
   where x.id is not null and x.lat between -90 and 90 and x.lng between -180 and 180
     and x.ts >= coalesce(v_room.started_at, v_room.created_at) - interval '1 minute'
     and x.ts <= least(now() + interval '5 minutes',
                       coalesce(v_room.ended_at, 'infinity'), coalesce(v_member.left_at, 'infinity'))
  on conflict (id) do nothing;

  if v_member.left_at is not null then return '{"status":"left"}'; end if;
  if v_room.status = 'active' and v_room.started_at < now() - interval '7 days' then
    perform app_private.end_room(p_room_id);
    return '{"status":"ended"}';
  end if;
  if v_room.status <> 'active' then return jsonb_build_object('status', v_room.status); end if;

  if p_live is not null then
    v_paused := coalesce((p_live->>'is_paused')::boolean, false);
    insert into public.member_positions as mp
      (room_id, user_id, lat, lng, accuracy, battery_pct, is_paused, is_sos, updated_at)
    values (p_room_id, auth.uid(), (p_live->>'latitude')::float8, (p_live->>'longitude')::float8,
            (p_live->>'accuracy')::float8, (p_live->>'battery_pct')::int, v_paused,
            exists (select 1 from public.sos_events where room_id = p_room_id
                     and triggered_by = auth.uid() and not is_cancelled), now())
    on conflict (room_id, user_id) do update
      set lat = coalesce(excluded.lat, mp.lat), lng = coalesce(excluded.lng, mp.lng),
          accuracy = coalesce(excluded.accuracy, mp.accuracy),
          battery_pct = coalesce(excluded.battery_pct, mp.battery_pct),
          is_paused = excluded.is_paused, is_sos = excluded.is_sos, updated_at = now();
    update public.rooms set last_activity_at = now()
     where id = p_room_id and last_activity_at < now() - interval '5 minutes';
  end if;
  return '{"status":"active"}';
end $$;

-- Called when the user taps Stop but stays in the room.
create or replace function public.stop_sharing(p_room_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  delete from public.member_positions where room_id = p_room_id and user_id = auth.uid();
  perform app_private.broadcast(p_room_id, 'location_stopped', jsonb_build_object('user_id', auth.uid()))
    where app_private.is_room_member(p_room_id);
  return '{"ok":true}';
end $$;

-- One JSON value, so the API row limit cannot cut a long trip short.
create or replace function public.get_room_routes(p_room_id uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(t.track), '[]') from (
    select jsonb_build_object('user_id', p.user_id, 'points', jsonb_agg(
             jsonb_build_array(p.lat, p.lng, extract(epoch from p.recorded_at), p.sos)
             order by p.recorded_at)) as track
      from public.route_points p
     where p.room_id = p_room_id and app_private.can_access_room(p_room_id)
       and p.recorded_at <= coalesce((select left_at from public.room_members
             where room_id = p_room_id and user_id = auth.uid()), 'infinity')
     group by p.user_id) t;
$$;

create or replace function public.send_message(p_id uuid, p_room_id uuid, p_content text,
  p_sent_at timestamptz default now())
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_msg public.room_messages;
begin
  select * into v_msg from public.room_messages where id = p_id;
  if v_msg.id is not null then
    if v_msg.sender_id <> auth.uid() then return '{"error":"invalid_message"}'; end if;
    return jsonb_build_object('message', to_jsonb(v_msg) - 'push_sent_at');
  end if;
  if not app_private.is_room_member(p_room_id) then return '{"error":"not_member"}'; end if;
  if length(trim(coalesce(p_content, ''))) not between 1 and 2000 then return '{"error":"invalid_message"}'; end if;
  insert into public.room_messages (id, room_id, sender_id, sender_name, content, created_at)
  values (p_id, p_room_id, auth.uid(),
          (select display_name from public.users where id = auth.uid()), trim(p_content),
          greatest(least(coalesce(p_sent_at, now()), now()), now() - interval '7 days'))
  returning * into v_msg;
  return jsonb_build_object('message', to_jsonb(v_msg) - 'push_sent_at');
end $$;

create or replace function public.drop_pin(p_id uuid, p_room_id uuid, p_type text, p_label text,
  p_note text, p_lat float8, p_lng float8)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_pin public.shared_pins;
begin
  if not app_private.is_room_member(p_room_id) then return '{"error":"not_member"}'; end if;
  if length(trim(coalesce(p_label, ''))) not between 1 and 80 or length(p_note) > 500
     or p_lat is null or p_lng is null
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    return '{"error":"invalid_pin"}';
  end if;
  insert into public.shared_pins (id, room_id, creator_id, type, label, note, latitude, longitude, is_active)
  values (p_id, p_room_id, auth.uid(), p_type, trim(p_label), nullif(trim(p_note), ''), p_lat, p_lng, true)
  returning * into v_pin;
  return jsonb_build_object('pin', to_jsonb(v_pin));
end $$;

create or replace function public.remove_pin(p_pin_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  update public.shared_pins p set is_active = false
    from public.rooms r
   where p.id = p_pin_id and r.id = p.room_id and app_private.is_room_member(r.id)
     and auth.uid() in (p.creator_id, r.created_by);
  if not found then return '{"error":"not_owner"}'; end if;
  return '{"ok":true}';
end $$;

-- Idempotent by p_id. There is no room-wide limit: two people can need help at once.
create or replace function public.trigger_sos(p_id uuid, p_room_id uuid,
  p_lat float8 default null, p_lng float8 default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_sos public.sos_events; v_lat float8 := p_lat; v_lng float8 := p_lng;
begin
  if not app_private.is_room_member(p_room_id) then return '{"error":"not_member"}'; end if;
  if (select status from public.rooms where id = p_room_id) <> 'active' then
    return '{"error":"room_not_active"}';
  end if;
  if v_lat is null or v_lng is null then
    select lat, lng into v_lat, v_lng from public.member_positions
     where room_id = p_room_id and user_id = auth.uid();
  end if;
  insert into public.sos_events (id, room_id, triggered_by, latitude, longitude)
  values (p_id, p_room_id, auth.uid(), v_lat, v_lng)
  on conflict (id) do nothing;
  select * into v_sos from public.sos_events where id = p_id;
  if v_sos.triggered_by <> auth.uid() then return '{"error":"not_owner"}'; end if;
  return jsonb_build_object('sos', to_jsonb(v_sos),
    'name', (select display_name from public.users where id = auth.uid()),
    'room_name', (select name from public.rooms where id = p_room_id));
end $$;

-- Cancelling an SOS the server has not seen yet records it as cancelled, so a
-- delayed trigger with the same id cannot raise it afterwards.
create or replace function public.cancel_sos(p_id uuid, p_room_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_sos public.sos_events;
begin
  if not exists (select 1 from public.sos_events where id = p_id) then
    if not app_private.is_room_member(p_room_id) then return '{"error":"not_member"}'; end if;
    insert into public.sos_events (id, room_id, triggered_by, is_cancelled, cancelled_at)
    values (p_id, p_room_id, auth.uid(), true, now()) on conflict (id) do nothing;
  end if;
  update public.sos_events set is_cancelled = true, cancelled_at = coalesce(cancelled_at, now())
   where id = p_id and triggered_by = auth.uid() returning * into v_sos;
  if v_sos.id is null then return '{"error":"not_owner"}'; end if;
  return jsonb_build_object('sos', to_jsonb(v_sos),
    'name', (select display_name from public.users where id = auth.uid()));
end $$;

create or replace function public.register_device(p_token text)
returns void language sql security definer set search_path = '' as $$
  insert into public.device_tokens (token, user_id)
  select p_token, auth.uid() where auth.uid() is not null and length(p_token) between 10 and 4096
  on conflict (token) do update set user_id = excluded.user_id, updated_at = now();
$$;

create or replace function public.unregister_device(p_token text)
returns void language sql security definer set search_path = '' as $$
  delete from public.device_tokens where token = p_token and user_id = auth.uid();
$$;

-- Removes everything about a user. Called only by the delete-account function.
create or replace function public.purge_user(p_user_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare r record; v_next uuid;
begin
  for r in select room_id from public.room_members where user_id = p_user_id and left_at is null loop
    perform app_private.leave_room(r.room_id, p_user_id);
  end loop;
  for r in select id from public.groups where owner_id = p_user_id loop
    select user_id into v_next from public.group_members
     where group_id = r.id and user_id <> p_user_id order by joined_at limit 1;
    if v_next is null then
      perform app_private.delete_room_data(ro.id) from public.rooms ro where ro.group_id = r.id;
      delete from public.group_members where group_id = r.id;
      delete from public.groups where id = r.id;
    else
      update public.groups set owner_id = v_next where id = r.id;
      update public.group_members set role = 'owner' where group_id = r.id and user_id = v_next;
    end if;
  end loop;
  update public.rooms ro set created_by = g.owner_id
    from public.groups g where g.id = ro.group_id and ro.created_by = p_user_id;
  delete from public.member_positions where user_id = p_user_id;
  delete from public.route_points where user_id = p_user_id;
  delete from public.room_messages where sender_id = p_user_id;
  delete from public.shared_pins where creator_id = p_user_id;
  delete from public.sos_events where triggered_by = p_user_id;
  if to_regclass('public.route_logs') is not null then
    execute 'delete from public.route_logs where user_id = $1' using p_user_id;
  end if;
  delete from public.room_members where user_id = p_user_id;
  delete from public.group_members where user_id = p_user_id;
  delete from public.device_tokens where user_id = p_user_id;
  delete from public.users where id = p_user_id;
end $$;

-- ── 7. Who may call what ────────────────────────────────────────────────────

do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as sig, n.nspname, p.proname from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'app_private'
        or (n.nspname = 'public' and p.proname in (
          'create_group','group_invite','join_group','remove_group_member','delete_group',
          'get_group_members','create_room','join_room','leave_room','set_room_status',
          'delete_room','get_room_members','report_location','stop_sharing','get_room_routes',
          'send_message','drop_pin','remove_pin','trigger_sos','cancel_sos',
          'register_device','unregister_device','purge_user'))
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
    execute format('grant execute on function %s to service_role', r.sig);
    if (r.nspname = 'public' and r.proname <> 'purge_user')
       or r.proname in ('is_group_member','is_room_member','can_access_room','topic_room') then
      execute format('grant execute on function %s to authenticated', r.sig);
    end if;
  end loop;
end $$;

-- ── 8. Avatar storage: each user writes only their own files ────────────────

do $$
begin
  insert into storage.buckets (id, name, public)
  values ('avatars', 'avatars', true), ('group-avatars', 'group-avatars', true)
  on conflict (id) do nothing;

  drop policy if exists syncme_avatar_write on storage.objects;
  create policy syncme_avatar_write on storage.objects for all to authenticated
    using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
    with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

  drop policy if exists syncme_group_avatar_write on storage.objects;
  create policy syncme_group_avatar_write on storage.objects for all to authenticated
    using (bucket_id = 'group-avatars' and exists (select 1 from public.groups g
            where g.id::text = (storage.foldername(objects.name))[1] and g.owner_id = auth.uid()))
    with check (bucket_id = 'group-avatars' and exists (select 1 from public.groups g
            where g.id::text = (storage.foldername(objects.name))[1] and g.owner_id = auth.uid()));
end $$;

commit;

-- ── 9. Scheduled cleanup (needs pg_cron, available on Supabase) ─────────────

do $$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('syncme-end-stale-rooms', '*/15 * * * *', 'select app_private.end_stale_rooms()');
  perform cron.schedule('syncme-purge-routes', '30 3 * * *', 'select app_private.purge_old_routes()');
exception when others then
  raise warning 'Cleanup jobs were not scheduled, enable pg_cron and re-run: %', sqlerrm;
end $$;
