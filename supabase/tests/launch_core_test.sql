\set ON_ERROR_STOP on
\set QUIET on
create function public.t(ok boolean, name text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAIL: %', name; end if; raise notice 'ok - %', name; end $$;
create function public.login(n int) returns void language sql as
  $$ select set_config('test.uid', '00000000-0000-0000-0000-00000000000' || n, false) $$;
create table public.v (k text primary key, val text); grant all on public.v to authenticated;

insert into auth.users select ('00000000-0000-0000-0000-00000000000' || n)::uuid from generate_series(1,5) n;
insert into public.users (id, google_uid, email, display_name, phone)
  select ('00000000-0000-0000-0000-00000000000' || n)::uuid, n, n || '@x.test', 'User ' || n, '555' || n
    from generate_series(1,5) n;

set role authenticated;
select login(1);
select t((select count(*) = 1 from users), 'a user reads only their own profile row');
insert into v select 'g', create_group('Trek')->'group'->>'id';
insert into v select 'gcode', group_invite((select val from v where k='g')::uuid)->>'invite_code';
select t(group_invite((select val from v where k='g')::uuid)->>'invite_code' = (select val from v where k='gcode'),
  'opening the invite screen keeps the shared code');

select login(2);
select t((select count(*) = 0 from groups), 'outsider cannot read groups');
select t(join_group('ZZZZZZ')->>'error' = 'invalid_code', 'bad code is refused');
select t(join_group(lower((select val from v where k='gcode')))->'group' is not null, 'join group by code');
select t(group_invite((select val from v where k='g')::uuid, true)->>'error' = 'not_owner', 'member cannot reset code');
select t((select count(*) = 2 from get_group_members((select val from v where k='g')::uuid)), 'member sees members');
do $$ begin
  begin insert into public.room_members (room_id, user_id) values (gen_random_uuid(), auth.uid());
  raise exception 'FAIL: direct insert allowed';
  exception when insufficient_privilege then raise notice 'ok - no direct membership insert'; end;
  begin perform public.purge_user(auth.uid()); raise exception 'FAIL: purge callable';
  exception when insufficient_privilege then raise notice 'ok - purge_user is server only'; end;
  begin perform app_private.end_room(gen_random_uuid()); raise exception 'FAIL: end_room callable';
  exception when insufficient_privilege then raise notice 'ok - private helpers are server only'; end;
end $$;

select login(3);
select join_group('AAAAA' || n) from generate_series(1,5) n \g /dev/null
select t(join_group((select val from v where k='gcode'))->>'error' = 'too_many_attempts', 'failed joins count toward the limit');

select login(1);
insert into v select 'r', create_room((select val from v where k='g')::uuid, 'Day 1')->'room'->>'id';
insert into v select 'rcode', room_code from rooms where id = (select val from v where k='r')::uuid;
select t(report_location((select val from v where k='r')::uuid)->>'status' = 'pending', 'no tracking before start');
select login(2);
select t(report_location((select val from v where k='r')::uuid)->>'status' = 'not_member', 'group member is not in the room yet');
select t(set_room_status((select val from v where k='r')::uuid, 'active')->>'error' = 'not_owner', 'member cannot start room');
select t(join_room(null, (select val from v where k='r')::uuid)->'room' is not null, 'group member joins by id');
select login(4);
select t((select count(*) = 0 from rooms), 'outsider cannot read rooms');
select t(join_room(null, (select val from v where k='r')::uuid)->>'error' = 'not_member', 'outsider cannot join by id');
select set_config('test.topic', 'room:' || (select val from v where k='r'), false) \g /dev/null
select t((select count(*) = 0 from realtime.messages), 'outsider cannot listen to the room');

select login(1);
select t(set_room_status((select val from v where k='r')::uuid, 'active')->'room'->>'status' = 'active', 'creator starts room');
select t(report_location((select val from v where k='r')::uuid,
  jsonb_build_array(jsonb_build_object('id','10000000-0000-0000-0000-000000000001','lat',18.5,'lng',73.8,'ts',now()),
                    jsonb_build_object('id','10000000-0000-0000-0000-000000000002','lat',999,'lng',73.8,'ts',now())),
  '{"latitude":18.5,"longitude":73.8,"battery_pct":80}')->>'status' = 'active', 'report location');
select report_location((select val from v where k='r')::uuid,
  jsonb_build_array(jsonb_build_object('id','10000000-0000-0000-0000-000000000001','lat',18.5,'lng',73.8,'ts',now()))) \g /dev/null
select t((select count(*) = 1 from route_points), 'retry does not duplicate and bad point is dropped');
select t((select count(*) > 0 from realtime.messages where event='location_update'), 'member hears live positions');
do $$ begin
  begin insert into realtime.messages (topic, event) values ('room:x', 'location_update');
  raise exception 'FAIL: client broadcast allowed';
  exception when insufficient_privilege then raise notice 'ok - client cannot fake a broadcast'; end;
end $$;

select report_location((select val from v where k='r')::uuid, '[]', '{"is_paused":true}') \g /dev/null
select t((select is_paused and lat = 18.5 from member_positions where user_id = auth.uid()), 'pause keeps the last place');

-- SOS
select login(2);
select t(trigger_sos('20000000-0000-0000-0000-000000000001', (select val from v where k='r')::uuid)->'sos' is not null, 'SOS without a GPS fix');
select login(1);
select t(trigger_sos('20000000-0000-0000-0000-000000000002', (select val from v where k='r')::uuid)->'sos' is not null, 'second SOS at the same time');
select t((select count(*) = 2 from member_positions where is_sos), 'both members show SOS');
select t(set_room_status((select val from v where k='r')::uuid, 'ended')->>'error' = 'sos_active', 'room cannot end over another SOS');
select cancel_sos('20000000-0000-0000-0000-000000000002', (select val from v where k='r')::uuid) \g /dev/null
select t((select not is_sos from member_positions where user_id = auth.uid()), 'cancel clears own SOS');
select t(cancel_sos('20000000-0000-0000-0000-000000000001', (select val from v where k='r')::uuid)->>'error' = 'not_owner', 'cannot cancel another SOS');
select cancel_sos('20000000-0000-0000-0000-000000000003', (select val from v where k='r')::uuid) \g /dev/null
select t((trigger_sos('20000000-0000-0000-0000-000000000003', (select val from v where k='r')::uuid)->'sos'->>'is_cancelled')::boolean, 'late trigger after cancel stays cancelled');
select login(2);
select cancel_sos('20000000-0000-0000-0000-000000000001', (select val from v where k='r')::uuid) \g /dev/null

-- Chat and pins
select t(send_message('30000000-0000-0000-0000-000000000001', (select val from v where k='r')::uuid, ' hi ')->'message'->>'content' = 'hi', 'send message');
select t(send_message('30000000-0000-0000-0000-000000000001', (select val from v where k='r')::uuid, 'hi')->'message' is not null, 'message retry is accepted');
select t((select count(*) = 1 from room_messages), 'message retry is not duplicated');
select t(drop_pin('40000000-0000-0000-0000-000000000001', (select val from v where k='r')::uuid, 'danger', 'Cliff', null, 18.5, 73.8)->'pin'->>'type' = 'danger', 'drop pin');
select t((select payload->'pin'->>'type' = 'danger' from realtime.messages where event='pin_changed'), 'live pin keeps its type');
select login(4);
select t(send_message(gen_random_uuid(), (select val from v where k='r')::uuid, 'x')->>'error' = 'not_member', 'outsider cannot chat');
select t(get_room_routes((select val from v where k='r')::uuid) = '[]', 'outsider cannot read routes');

-- Leave, rejoin, hand over, late upload
select login(2);
select leave_room((select val from v where k='r')::uuid) \g /dev/null
select t(report_location((select val from v where k='r')::uuid)->>'status' = 'left', 'tracker is told about leaving');
select t(join_room((select val from v where k='rcode'))->'room' is not null, 'rejoin by code');
select t((select left_at is null from room_members where user_id = auth.uid()), 'rejoined member is visible');
select login(1);
select leave_room((select val from v where k='r')::uuid) \g /dev/null
select t((select created_by::text like '%2' from rooms), 'room is handed over when the creator leaves');
select login(2);
select set_room_status((select val from v where k='r')::uuid, 'ended') \g /dev/null
select t(report_location((select val from v where k='r')::uuid, jsonb_build_array(
  jsonb_build_object('id','10000000-0000-0000-0000-000000000003','lat',18.5,'lng',73.8,'ts',now() - interval '1 second'),
  jsonb_build_object('id','10000000-0000-0000-0000-000000000004','lat',18.5,'lng',73.8,'ts',now() + interval '1 minute')))->>'status' = 'ended', 'tracker is told about the end');
select t((select count(*) = 1 from route_points), 'offline points from before the end are kept, later ones dropped');
select t((select count(*) = 0 from member_positions), 'live positions are erased at the end');

-- Stale room, group exit, account deletion
select login(1);
insert into v select 'r2', create_room((select val from v where k='g')::uuid, 'Day 2', null, true)->'room'->>'id';
select login(2);
select join_room(null, (select val from v where k='r2')::uuid) \g /dev/null
reset role;
update rooms set last_activity_at = now() - interval '13 hours' where id = (select val from v where k='r2')::uuid;
select app_private.end_stale_rooms() \g /dev/null
select t((select status = 'ended' from rooms where id = (select val from v where k='r2')::uuid), 'abandoned room ends itself');
set role authenticated;
select login(1);
insert into v select 'r3', create_room((select val from v where k='g')::uuid, 'Day 3', null, true)->'room'->>'id';
select login(2);
select join_room(null, (select val from v where k='r3')::uuid) \g /dev/null
select t(remove_group_member((select val from v where k='g')::uuid, '00000000-0000-0000-0000-000000000001')->>'error' = 'owner_cannot_leave', 'owner cannot be removed');
select login(1);
select remove_group_member((select val from v where k='g')::uuid, '00000000-0000-0000-0000-000000000002') \g /dev/null
select login(2);
select t(report_location((select val from v where k='r3')::uuid)->>'status' = 'left', 'removal from the group ends live access');
select t(join_room(null, (select val from v where k='r3')::uuid)->>'error' = 'not_member', 'removed member cannot rejoin by id');
insert into storage.objects (bucket_id, name) values ('avatars', auth.uid() || '/avatar.jpg');
do $$ begin
  insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-000000000001/avatar.jpg');
  raise exception 'FAIL: wrote another avatar';
exception when insufficient_privilege then raise notice 'ok - cannot overwrite another avatar'; end $$;
select join_group((select val from v where k='gcode')) \g /dev/null
reset role;
select purge_user('00000000-0000-0000-0000-000000000001') \g /dev/null
select t((select owner_id::text like '%2' from groups), 'group survives when its owner deletes the account');
select t((select count(*) = 0 from users where id::text like '%1'), 'account data is erased');
set role authenticated;
select login(2);
select t(delete_group((select val from v where k='g')::uuid)->>'ok' = 'true', 'owner deletes group');
reset role;
select t((select count(*) = 0 from rooms) and (select count(*) = 0 from groups), 'group deletion removes its rooms');
select t(not exists (select 1 from pg_class c, unnest(array['SELECT','INSERT','UPDATE','DELETE','TRUNCATE']) p
  where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and has_table_privilege('anon', c.oid, p)),
  'signed-out visitors have no table rights');
select t(not has_column_privilege('authenticated', 'public.groups', 'max_members', 'UPDATE')
  and not has_column_privilege('authenticated', 'public.groups', 'invite_code', 'UPDATE')
  and has_column_privilege('authenticated', 'public.groups', 'name', 'UPDATE')
  and has_column_privilege('authenticated', 'public.users', 'bio', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.rooms', 'INSERT'),
  'the app can edit only the intended columns');
