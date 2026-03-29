class SupabaseConstants {
  // Project - hardcoded for production
  static const String supabaseUrl = 'https://rgicyohmwpcgxledkplo.supabase.co';
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJnaWN5b2htd3BjZ3hsZWRrcGxvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzI1NDg1MDEsImV4cCI6MjA4ODEyNDUwMX0.N2HzyU-QDaeWE5tpC0-465ZipDIB4G0lQl95uj7ALWI';
  // Tables
  static const String usersTable = 'users';
  static const String groupsTable = 'groups';
  static const String groupMembersTable = 'group_members';
  static const String roomsTable = 'rooms';
  static const String roomMembersTable = 'room_members';
  static const String sosEventsTable = 'sos_events';
  static const String sharedPinsTable = 'shared_pins';
  static const String routeLogsTable = 'route_logs';

  // Storage buckets
  static const String avatarsBucket = 'avatars';
  static const String groupAvatarsBucket = 'group-avatars';

  // Realtime channel patterns
  static const String locationChannel = 'room:{roomId}:locations';
  static const String chatChannel = 'room:{roomId}:chat';
  static const String pinsChannel = 'room:{roomId}:pins';
  static const String presenceChannel = 'room:{roomId}:presence';

  // Realtime broadcast event types
  static const String locationUpdateEvent = 'location_update';
  static const String chatMessageEvent = 'chat_message';
  static const String pinActionEvent = 'pin_action';

  // Edge functions
  static const String triggerSosFunction = 'trigger-sos';
  static const String cancelSosFunction = 'cancel-sos';
  static const String endRoomFunction = 'end-room';
  static const String generateInviteFunction = 'generate-invite';
  static const String generateRoomLinkFunction = 'generate-room-link';
  static const String updateFcmTokenFunction = 'update-fcm-token';
}