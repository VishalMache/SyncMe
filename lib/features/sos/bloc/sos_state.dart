import 'package:equatable/equatable.dart';

enum SosPhase {
  idle,

  /// Not confirmed by the server yet. It is sent again until it is.
  sending,

  /// Live on every open map, and pushed to [SosState.notified] people.
  active,

  /// Cancelled here, but the group has not been told yet.
  cancelling,
}

class SosState extends Equatable {
  final SosPhase phase;
  final String? roomId;
  final int notified;

  /// Set when an attempt failed, so the user knows to call for help directly.
  final bool failing;
  final String? error;

  const SosState({
    this.phase = SosPhase.idle,
    this.roomId,
    this.notified = 0,
    this.failing = false,
    this.error,
  });

  bool get isRaised => phase == SosPhase.sending || phase == SosPhase.active;

  @override
  List<Object?> get props => [phase, roomId, notified, failing, error];
}
