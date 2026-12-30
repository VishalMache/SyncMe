-- Minimal stand-ins for the parts Supabase provides. Local tests only.
create role anon; create role authenticated; create role service_role bypassrls;
-- Supabase gives these rights on every new table.
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
create schema auth; create schema realtime; create schema storage;
grant usage on schema auth, realtime, storage, public to anon, authenticated, service_role;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as
  $$ select nullif(current_setting('test.uid', true), '')::uuid $$;
create table realtime.messages (id bigserial, topic text, event text, payload jsonb, private boolean);
alter table realtime.messages enable row level security;
grant select, insert on realtime.messages to authenticated;
create function realtime.topic() returns text language sql stable as
  $$ select current_setting('test.topic', true) $$;
create function realtime.send(payload jsonb, event text, topic text, private boolean default true)
  returns void language sql as
  $$ insert into realtime.messages (topic, event, payload, private) values (topic, event, payload, private) $$;
create table storage.buckets (id text primary key, name text, public boolean);
create table storage.objects (id bigserial, bucket_id text, name text);
alter table storage.objects enable row level security;
grant all on storage.objects to authenticated; grant usage on all sequences in schema storage to authenticated;
create function storage.foldername(name text) returns text[] language sql immutable as
  $$ select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
