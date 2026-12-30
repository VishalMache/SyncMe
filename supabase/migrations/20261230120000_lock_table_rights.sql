-- Supabase gives anon and authenticated every right on new public tables.
-- Row level security already blocks them. This also removes the rights, and
-- limits direct writes to the columns the app edits.
revoke all on all tables in schema public from anon, authenticated;
alter default privileges in schema public revoke all on tables from anon, authenticated;

grant select on public.users, public.groups, public.group_members, public.rooms,
  public.room_members, public.room_messages, public.shared_pins,
  public.sos_events, public.member_positions, public.route_points
  to authenticated;
grant insert (id, google_uid, email, display_name, avatar_url, created_at, updated_at),
  update (display_name, avatar_url, phone, bio, updated_at)
  on public.users to authenticated;
grant update (name, description, avatar_url, updated_at) on public.groups to authenticated;
