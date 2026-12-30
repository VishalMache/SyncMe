import 'dart:convert';

/// The one trip this phone is sharing its location with. Saved on disk so the
/// background tracker and a restarted app agree on what is being shared.
class TripSession {
  final String roomId;
  final String roomName;
  final String userId;
  final String? meshKey;
  final bool paused;

  const TripSession({
    required this.roomId,
    required this.roomName,
    required this.userId,
    this.meshKey,
    this.paused = false,
  });

  TripSession withPaused(bool paused) => TripSession(
        roomId: roomId,
        roomName: roomName,
        userId: userId,
        meshKey: meshKey,
        paused: paused,
      );

  factory TripSession.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return TripSession(
      roomId: j['room_id'] as String,
      roomName: j['room_name'] as String,
      userId: j['user_id'] as String,
      meshKey: j['mesh_key'] as String?,
      paused: j['paused'] == true,
    );
  }

  String encode() => jsonEncode({
        'room_id': roomId,
        'room_name': roomName,
        'user_id': userId,
        'mesh_key': meshKey,
        'paused': paused,
      });
}

/// What the user asked for: raise this SOS, or cancel it.
class SosRequest {
  final String id;
  final String roomId;
  final String userId;
  final double? latitude;
  final double? longitude;
  final bool cancelled;

  const SosRequest({
    required this.id,
    required this.roomId,
    required this.userId,
    this.latitude,
    this.longitude,
    this.cancelled = false,
  });

  SosRequest cancel() => SosRequest(
        id: id,
        roomId: roomId,
        userId: userId,
        latitude: latitude,
        longitude: longitude,
        cancelled: true,
      );

  factory SosRequest.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return SosRequest(
      id: j['id'] as String,
      roomId: j['room_id'] as String,
      userId: j['user_id'] as String,
      latitude: (j['latitude'] as num?)?.toDouble(),
      longitude: (j['longitude'] as num?)?.toDouble(),
      cancelled: j['cancelled'] == true,
    );
  }

  String encode() => jsonEncode({
        'id': id,
        'room_id': roomId,
        'user_id': userId,
        'latitude': latitude,
        'longitude': longitude,
        'cancelled': cancelled,
      });
}

/// What the server answered for a [SosRequest].
class SosReceipt {
  final String id;
  final bool cancelled;
  final int notified;

  /// Set when the server refused for good, so retrying cannot help.
  final String? error;

  const SosReceipt({
    required this.id,
    required this.cancelled,
    this.notified = 0,
    this.error,
  });

  bool answers(SosRequest r) => id == r.id && cancelled == r.cancelled;

  factory SosReceipt.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return SosReceipt(
      id: j['id'] as String,
      cancelled: j['cancelled'] == true,
      notified: j['notified'] as int? ?? 0,
      error: j['error'] as String?,
    );
  }

  String encode() => jsonEncode(
      {'id': id, 'cancelled': cancelled, 'notified': notified, 'error': error});
}

/// One GPS reading.
class Fix {
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime time;

  const Fix(this.latitude, this.longitude, this.accuracy, this.time);
}

/// A route point waiting for the server to confirm it.
class TrackPoint {
  final String id;
  final String roomId;
  final String userId;
  final Fix fix;
  final bool sos;

  const TrackPoint({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.fix,
    this.sos = false,
  });

  /// Shape expected by the `report_location` server function.
  Map<String, dynamic> toServer() => {
        'id': id,
        'lat': fix.latitude,
        'lng': fix.longitude,
        'accuracy': fix.accuracy,
        'sos': sos,
        'ts': fix.time.toUtc().toIso8601String(),
      };

  String encode() =>
      jsonEncode({...toServer(), 'room_id': roomId, 'user_id': userId});

  factory TrackPoint.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return TrackPoint(
      id: j['id'] as String,
      roomId: j['room_id'] as String,
      userId: j['user_id'] as String,
      sos: j['sos'] == true,
      fix: Fix(
        (j['lat'] as num).toDouble(),
        (j['lng'] as num).toDouble(),
        (j['accuracy'] as num).toDouble(),
        DateTime.parse(j['ts'] as String),
      ),
    );
  }
}
