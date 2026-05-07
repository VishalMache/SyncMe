-- ============================================================================
-- SyncUp Security & Performance Migration
-- Run this in the Supabase SQL Editor (Dashboard → SQL Editor → New query)
-- ============================================================================
-- This script addresses:
--   1. Missing foreign key indexes for performance
--   2. RLS policies for group/room code lookups (prevent unauthenticated access)
--   3. Rate limiting function for join-by-code RPCs
-- ============================================================================

-- ────────────────────────────────────────────────────────────────────────────
-- 1. MISSING FOREIGN KEY INDEXES
-- PostgreSQL does NOT auto-create indexes on foreign keys.
-- Without these, every JOIN/WHERE on these columns is a full table scan.
-- ────────────────────────────────────────────────────────────────────────────

-- group_members
CREATE INDEX IF NOT EXISTS idx_group_members_group_id 
  ON group_members(group_id);
CREATE INDEX IF NOT EXISTS idx_group_members_user_id 
  ON group_members(user_id);

-- rooms
CREATE INDEX IF NOT EXISTS idx_rooms_group_id 
  ON rooms(group_id);
CREATE INDEX IF NOT EXISTS idx_rooms_created_by 
  ON rooms(created_by);
CREATE INDEX IF NOT EXISTS idx_rooms_room_code 
  ON rooms(room_code);
CREATE INDEX IF NOT EXISTS idx_rooms_status 
  ON rooms(status);

-- room_members
CREATE INDEX IF NOT EXISTS idx_room_members_room_id 
  ON room_members(room_id);
CREATE INDEX IF NOT EXISTS idx_room_members_user_id 
  ON room_members(user_id);

-- route_logs
CREATE INDEX IF NOT EXISTS idx_route_logs_room_id 
  ON route_logs(room_id);
CREATE INDEX IF NOT EXISTS idx_route_logs_user_id 
  ON route_logs(user_id);

-- sos_events
CREATE INDEX IF NOT EXISTS idx_sos_events_room_id 
  ON sos_events(room_id);
CREATE INDEX IF NOT EXISTS idx_sos_events_user_id 
  ON sos_events(user_id);

-- shared_pins
CREATE INDEX IF NOT EXISTS idx_shared_pins_room_id 
  ON shared_pins(room_id);

-- groups invite_code (for join-by-code lookups)
CREATE INDEX IF NOT EXISTS idx_groups_invite_code 
  ON groups(invite_code);


-- ────────────────────────────────────────────────────────────────────────────
-- 2. ROW LEVEL SECURITY (RLS) POLICIES
-- Ensure all tables have RLS enabled and proper policies.
-- The critical gap: invite_code / room_code lookups should require auth.
-- ────────────────────────────────────────────────────────────────────────────

-- Enable RLS on all tables (idempotent)
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE group_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE room_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE sos_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE shared_pins ENABLE ROW LEVEL SECURITY;
ALTER TABLE route_logs ENABLE ROW LEVEL SECURITY;

-- ── users ──────────────────────────────────────────────────────────────────
-- Users can read any user's public profile, but only update their own.
CREATE POLICY IF NOT EXISTS "Users can read all profiles" 
  ON users FOR SELECT 
  USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Users can update own profile" 
  ON users FOR UPDATE 
  USING (auth.uid() = id);

CREATE POLICY IF NOT EXISTS "Users can insert own profile" 
  ON users FOR INSERT 
  WITH CHECK (auth.uid() = id);

-- ── groups ─────────────────────────────────────────────────────────────────
-- Only authenticated users can read groups (prevents unauthenticated code lookup)
CREATE POLICY IF NOT EXISTS "Authenticated users can read groups" 
  ON groups FOR SELECT 
  USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Owner can update group" 
  ON groups FOR UPDATE 
  USING (auth.uid() = owner_id);

CREATE POLICY IF NOT EXISTS "Authenticated users can create groups" 
  ON groups FOR INSERT 
  WITH CHECK (auth.role() = 'authenticated');

-- ── group_members ──────────────────────────────────────────────────────────
CREATE POLICY IF NOT EXISTS "Members can read group membership" 
  ON group_members FOR SELECT 
  USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Authenticated users can join groups" 
  ON group_members FOR INSERT 
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Owner can remove members" 
  ON group_members FOR DELETE 
  USING (
    auth.uid() = user_id  -- Can leave yourself
    OR auth.uid() = (SELECT owner_id FROM groups WHERE id = group_id)  -- Owner can remove
  );

-- ── rooms ──────────────────────────────────────────────────────────────────
-- Only authenticated users can read rooms (prevents unauthenticated room_code lookup)
CREATE POLICY IF NOT EXISTS "Authenticated users can read rooms" 
  ON rooms FOR SELECT 
  USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Group members can create rooms" 
  ON rooms FOR INSERT 
  WITH CHECK (
    auth.role() = 'authenticated'
    AND EXISTS (
      SELECT 1 FROM group_members 
      WHERE group_id = rooms.group_id AND user_id = auth.uid()
    )
  );

CREATE POLICY IF NOT EXISTS "Creator can update room" 
  ON rooms FOR UPDATE 
  USING (auth.uid() = created_by);

CREATE POLICY IF NOT EXISTS "Creator can delete room" 
  ON rooms FOR DELETE 
  USING (auth.uid() = created_by);

-- ── room_members ───────────────────────────────────────────────────────────
CREATE POLICY IF NOT EXISTS "Authenticated users can read room members" 
  ON room_members FOR SELECT 
  USING (auth.role() = 'authenticated');

CREATE POLICY IF NOT EXISTS "Authenticated users can join rooms" 
  ON room_members FOR INSERT 
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Members can leave rooms" 
  ON room_members FOR UPDATE 
  USING (auth.uid() = user_id);

-- ── route_logs ─────────────────────────────────────────────────────────────
CREATE POLICY IF NOT EXISTS "Room members can read route logs" 
  ON route_logs FOR SELECT 
  USING (
    EXISTS (
      SELECT 1 FROM room_members 
      WHERE room_id = route_logs.room_id AND user_id = auth.uid()
    )
  );

CREATE POLICY IF NOT EXISTS "Users can insert own route logs" 
  ON route_logs FOR INSERT 
  WITH CHECK (auth.uid() = user_id);

-- ── shared_pins ────────────────────────────────────────────────────────────
CREATE POLICY IF NOT EXISTS "Room members can read pins" 
  ON shared_pins FOR SELECT 
  USING (
    EXISTS (
      SELECT 1 FROM room_members 
      WHERE room_id = shared_pins.room_id AND user_id = auth.uid()
    )
  );

CREATE POLICY IF NOT EXISTS "Room members can create pins" 
  ON shared_pins FOR INSERT 
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM room_members 
      WHERE room_id = shared_pins.room_id AND user_id = auth.uid()
    )
  );

-- ── sos_events ─────────────────────────────────────────────────────────────
CREATE POLICY IF NOT EXISTS "Room members can read SOS events" 
  ON sos_events FOR SELECT 
  USING (
    EXISTS (
      SELECT 1 FROM room_members 
      WHERE room_id = sos_events.room_id AND user_id = auth.uid()
    )
  );

CREATE POLICY IF NOT EXISTS "Users can create own SOS events" 
  ON sos_events FOR INSERT 
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY IF NOT EXISTS "Users can update own SOS events" 
  ON sos_events FOR UPDATE 
  USING (auth.uid() = user_id);


-- ────────────────────────────────────────────────────────────────────────────
-- 3. SERVER-SIDE RATE LIMITING for join-by-code
-- Creates a table to track join attempts and a function to enforce limits.
-- ────────────────────────────────────────────────────────────────────────────

-- Rate limit tracking table
CREATE TABLE IF NOT EXISTS join_rate_limits (
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  attempted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  action TEXT NOT NULL  -- 'group_join' or 'room_join'
);

CREATE INDEX IF NOT EXISTS idx_join_rate_limits_user_action 
  ON join_rate_limits(user_id, action, attempted_at DESC);

-- Function: check and enforce rate limit (5 attempts per minute per action)
CREATE OR REPLACE FUNCTION check_join_rate_limit(
  p_user_id UUID,
  p_action TEXT,
  p_max_attempts INT DEFAULT 5,
  p_window_seconds INT DEFAULT 60
) RETURNS BOOLEAN AS $$
DECLARE
  recent_count INT;
BEGIN
  -- Count recent attempts
  SELECT COUNT(*) INTO recent_count
  FROM join_rate_limits
  WHERE user_id = p_user_id
    AND action = p_action
    AND attempted_at > now() - (p_window_seconds || ' seconds')::interval;

  IF recent_count >= p_max_attempts THEN
    RETURN FALSE;  -- Rate limited
  END IF;

  -- Record this attempt
  INSERT INTO join_rate_limits (user_id, action)
  VALUES (p_user_id, p_action);

  -- Cleanup old entries (older than 1 hour)
  DELETE FROM join_rate_limits 
  WHERE attempted_at < now() - interval '1 hour';

  RETURN TRUE;  -- Allowed
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Enable RLS on rate limit table
ALTER TABLE join_rate_limits ENABLE ROW LEVEL SECURITY;

CREATE POLICY IF NOT EXISTS "Users can only see own rate limits"
  ON join_rate_limits FOR SELECT
  USING (auth.uid() = user_id);


-- ────────────────────────────────────────────────────────────────────────────
-- VERIFICATION QUERIES
-- Run these after the migration to verify everything is in place.
-- ────────────────────────────────────────────────────────────────────────────

-- Check all indexes exist:
-- SELECT indexname, tablename FROM pg_indexes 
-- WHERE schemaname = 'public' AND indexname LIKE 'idx_%'
-- ORDER BY tablename;

-- Check RLS is enabled on all tables:
-- SELECT tablename, rowsecurity FROM pg_tables 
-- WHERE schemaname = 'public' 
-- ORDER BY tablename;

-- Check policies:
-- SELECT tablename, policyname FROM pg_policies 
-- WHERE schemaname = 'public' 
-- ORDER BY tablename;
