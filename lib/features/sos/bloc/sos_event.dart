sealed class SosEvent {
  const SosEvent();
}

class SosTriggerRequested extends SosEvent {
  final String roomId;
  final String userId;

  /// Null when the position is not known. The server then uses the last one.
  final double? latitude;
  final double? longitude;

  const SosTriggerRequested({
    required this.roomId,
    required this.userId,
    this.latitude,
    this.longitude,
  });
}

class SosCancelRequested extends SosEvent {
  const SosCancelRequested();
}

/// Read the saved SOS again, for example after a restart.
class SosChecked extends SosEvent {
  const SosChecked();
}
