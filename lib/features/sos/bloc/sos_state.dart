import 'package:equatable/equatable.dart';

abstract class SosState extends Equatable {
  const SosState();
  @override
  List<Object?> get props => [];
}

class SosIdle extends SosState {
  const SosIdle();
}

class SosTriggering extends SosState {
  const SosTriggering();
}

class SosActive extends SosState {
  final DateTime triggeredAt;
  final String sosEventId;
  const SosActive(this.triggeredAt, this.sosEventId);
  
  @override
  List<Object?> get props => [triggeredAt, sosEventId];
}

class SosCancelling extends SosState {
  const SosCancelling();
}

class SosError extends SosState {
  final String message;
  const SosError(this.message);
  
  @override
  List<Object?> get props => [message];
}
