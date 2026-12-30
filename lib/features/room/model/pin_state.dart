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
  static const _offlineThreshold = Duration(minutes: 2);

  /// True when nothing was heard from the member for two minutes.
  static bool isStale(Map<String, dynamic> payload) {
    final seen = DateTime.tryParse(payload['timestamp'] as String? ?? '');
    return seen != null && DateTime.now().difference(seen) > _offlineThreshold;
  }

  /// Resolve pin state from a broadcast payload.
  static PinState from({
    required Map<String, dynamic> payload,
    required String currentUid,
  }) {
    if (payload['user_id'] == currentUid) return PinState.self;
    if (payload['is_sos'] == true) return PinState.sos;
    return isStale(payload) ? PinState.offline : PinState.other;
  }
}
