import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/route_utils.dart';

class RouteRepository {
  final SupabaseClient _client = Supabase.instance.client;

  /// Recorded route of every member, by user id.
  Future<Map<String, RouteTrack>> getTracks(String roomId) async {
    final rows = await _client
        .rpc('get_room_routes', params: {'p_room_id': roomId}) as List;
    return {
      for (final row in rows.cast<Map<String, dynamic>>())
        if ((row['points'] as List).isNotEmpty)
        row['user_id'] as String: RouteTrack.fromServer(row['points'] as List),
    };
  }
}
