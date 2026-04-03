import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/route_log_model.dart';

class RouteRepository {
  final SupabaseClient _client = Supabase.instance.client;

  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  // ── 1. Append a single GPS point to the user's route history ──────────────
  Future<void> appendPoint({
    required String roomId,
    required double latitude,
    required double longitude,
    required bool isSos,
  }) async {
    try {
      final point = {
        'lat': latitude,
        'lng': longitude,
        'ts': DateTime.now().toUtc().toIso8601String(),
        'sos': isSos,
      };

      await _client.rpc('append_route_point', params: {
        'p_room_id': roomId,
        'p_user_id': _uid,
        'p_point': point,
      });

      debugPrint('📍 ROUTE: appended point to DB');
    } catch (e) {
      debugPrint('⚠️ ROUTE: failed to append point → $e');
    }
  }

  // ── 2. Fetch the massive route logs for the entire room at the end ────────
  Future<List<RouteLogModel>> getRouteLogs(String roomId) async {
    final response = await _client
        .from('route_logs')
        .select()
        .eq('room_id', roomId);
    
    return response.map<RouteLogModel>((r) => RouteLogModel.fromJson(r)).toList();
  }
}
