import 'package:equatable/equatable.dart';

abstract class SosEvent extends Equatable {
  const SosEvent();
  @override
  List<Object?> get props => [];
}

class SosTriggerRequested extends SosEvent {
  final String roomId;
  final double latitude;
  final double longitude;
  
  const SosTriggerRequested({
    required this.roomId,
    required this.latitude,
    required this.longitude,
  });
  
  @override
  List<Object?> get props => [roomId, latitude, longitude];
}

class SosCancelRequested extends SosEvent {
  final String roomId;
  final String sosEventId;
  const SosCancelRequested({
    required this.roomId,
    required this.sosEventId,
  });
  
  @override
  List<Object?> get props => [roomId, sosEventId];
}
