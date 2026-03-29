/// Classifies a location payload into one of four map pin states.
enum PinState {
  /// MAP-002: The current user's own pin.
  self,

  /// MAP-003: User triggered SOS — bright red urgent pin.
  sos,

  /// MAP-004: No update received for > 2 min — greyed-out cached pin.
  offline,

  /// MAP-001: Another active member — battery-colour-coded ring.
  other,
}

extension PinStateX on PinState {
  static const _offlineThreshold = Duration(seconds: 30);

  /// Resolve pin state from a broadcast payload.
  static PinState from({
    required Map<String, dynamic> payload,
    required String currentUid,
  }) {
    final userId = payload['user_id'] as String? ?? '';
    if (userId == currentUid) return PinState.self;

    if (payload['is_sos'] == true) return PinState.sos;

    final ts = payload['timestamp'] as String?;
    if (ts != null) {
      final lastSeen = DateTime.tryParse(ts)?.toLocal();
      if (lastSeen != null &&
          DateTime.now().difference(lastSeen) > _offlineThreshold) {
        return PinState.offline;
      }
    }

    return PinState.other;
  }
}
