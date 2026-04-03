import 'dart:math';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../features/room/model/route_log_model.dart';
import '../../features/room/model/room_member_model.dart';

class RouteUtils {
  static const double _earthRadiusMeters = 6371000;

  // ── 1. Parse JSONB paths on Isolate ───────────────────────────────────────
  static Map<String, List<LatLng>> decodeRoutes(List<RouteLogModel> logs) {
    // This expects to run inside compute() so it doesn't block UI on massive JSON arrays
    final Map<String, List<LatLng>> routes = {};
    for (final log in logs) {
      final List<LatLng> path = [];
      for (final point in log.path) {
        if (point['lat'] != null && point['lng'] != null) {
          path.add(LatLng(
            (point['lat'] as num).toDouble(),
            (point['lng'] as num).toDouble(),
          ));
        }
      }
      routes[log.userId] = path;
    }
    return routes;
  }

  // ── 2. Haversine Distance (Meters) ────────────────────────────────────────
  static double calculateTotalDistance(List<LatLng> path) {
    if (path.length < 2) return 0.0;
    double total = 0.0;
    for (int i = 0; i < path.length - 1; i++) {
      total += _haversineDistance(path[i], path[i + 1]);
    }
    return total;
  }

  static double _haversineDistance(LatLng p1, LatLng p2) {
    final dLat = _degreesToRadians(p2.latitude - p1.latitude);
    final dLon = _degreesToRadians(p2.longitude - p1.longitude);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degreesToRadians(p1.latitude)) *
            cos(_degreesToRadians(p2.latitude)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  static double _degreesToRadians(double degrees) {
    return degrees * pi / 180;
  }

  // ── 3. Map Bounds Calculator ─────────────────────────────────────────────
  static LatLngBounds? getCameraBounds(Map<String, List<LatLng>> routes) {
    if (routes.isEmpty) return null;

    double? minLat, maxLat, minLng, maxLng;
    for (final path in routes.values) {
      for (final pt in path) {
        if (minLat == null || pt.latitude < minLat) minLat = pt.latitude;
        if (maxLat == null || pt.latitude > maxLat) maxLat = pt.latitude;
        if (minLng == null || pt.longitude < minLng) minLng = pt.longitude;
        if (maxLng == null || pt.longitude > maxLng) maxLng = pt.longitude;
      }
    }

    if (minLat == null) return null;

    return LatLngBounds(
      southwest: LatLng(minLat, minLng!),
      northeast: LatLng(maxLat!, maxLng!),
    );
  }

  // ── 4. Stat Extractors ───────────────────────────────────────────────────
  static int countSosEvents(List<RouteLogModel> logs) {
    int count = 0;
    for (final log in logs) {
      for (final pt in log.path) {
        if (pt['sos'] == true) count++;
      }
    }
    // Consecutive SOS points count as 1 event?
    // For simplicity, just return raw SOS tick count or group them by 1m gaps.
    return count;
  }

  static Duration calculateDuration(List<RouteLogModel> logs) {
    if (logs.isEmpty) return Duration.zero;
    
    DateTime? earliest;
    DateTime? latest;

    for (final log in logs) {
      if (log.path.isEmpty) continue;
      
      final firstTs = DateTime.tryParse(log.path.first['ts'] as String? ?? '');
      final lastTs = DateTime.tryParse(log.path.last['ts'] as String? ?? '');

      if (firstTs != null) {
        if (earliest == null || firstTs.isBefore(earliest)) earliest = firstTs;
      }
      if (lastTs != null) {
        if (latest == null || lastTs.isAfter(latest)) latest = lastTs;
      }
    }

    if (earliest != null && latest != null) {
      return latest.difference(earliest);
    }
    return Duration.zero;
  }
}
