import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/location_service.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class LocationEvent extends Equatable {
  const LocationEvent();
  @override
  List<Object?> get props => [];
}

class LocationTrackingStarted extends LocationEvent {
  final String roomId;
  final String? displayName;
  final String? avatarUrl;
  const LocationTrackingStarted(this.roomId, {this.displayName, this.avatarUrl});
  @override
  List<Object?> get props => [roomId, displayName, avatarUrl];
}

class LocationTrackingStopped extends LocationEvent {
  const LocationTrackingStopped();
}

class LocationSubscriptionStarted extends LocationEvent {
  final String roomId;
  const LocationSubscriptionStarted(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class LocationSubscriptionStopped extends LocationEvent {
  const LocationSubscriptionStopped();
}

class LocationPermissionRequested extends LocationEvent {
  const LocationPermissionRequested();
}

class LocationTrackingPaused extends LocationEvent {
  const LocationTrackingPaused();
}

class LocationTrackingResumed extends LocationEvent {
  const LocationTrackingResumed();
}

// Internal
class _MemberLocationReceived extends LocationEvent {
  final Map<String, dynamic> payload;
  const _MemberLocationReceived(this.payload);
  @override
  List<Object?> get props => [payload];
}

// ── States ────────────────────────────────────────────────────────────────────

abstract class LocationState extends Equatable {
  const LocationState();
  @override
  List<Object?> get props => [];
}

class LocationInitial extends LocationState {
  const LocationInitial();
}

class LocationPermissionDenied extends LocationState {
  const LocationPermissionDenied();
}

class LocationTracking extends LocationState {
  final String roomId;
  // Map of userId → latest payload
  final Map<String, Map<String, dynamic>> memberLocations;
  const LocationTracking({
    required this.roomId,
    this.memberLocations = const {},
  });
  @override
  List<Object?> get props => [roomId, memberLocations];
}

class LocationStopped extends LocationState {
  const LocationStopped();
}

class LocationError extends LocationState {
  final String message;
  const LocationError(this.message);
  @override
  List<Object?> get props => [message];
}

// ── Bloc ──────────────────────────────────────────────────────────────────────

class LocationBloc extends Bloc<LocationEvent, LocationState> {
  final LocationService _locationService;
  RealtimeChannel? _channel;

  LocationBloc({required LocationService locationService})
      : _locationService = locationService,
        super(const LocationInitial()) {
    on<LocationPermissionRequested>(_onPermissionRequested);
    on<LocationTrackingStarted>(_onTrackingStarted);
    on<LocationTrackingStopped>(_onTrackingStopped);
    on<LocationSubscriptionStarted>(_onSubscriptionStarted);
    on<LocationSubscriptionStopped>(_onSubscriptionStopped);
    on<LocationTrackingPaused>(_onTrackingPaused);
    on<LocationTrackingResumed>(_onTrackingResumed);
    on<_MemberLocationReceived>(_onMemberLocationReceived);
  }

  Future<void> _onPermissionRequested(
    LocationPermissionRequested event,
    Emitter<LocationState> emit,
  ) async {
    final granted = await _locationService.requestLocationPermissions();
    if (!granted) emit(const LocationPermissionDenied());
  }

  Future<void> _onTrackingStarted(
    LocationTrackingStarted event,
    Emitter<LocationState> emit,
  ) async {
    try {
      await _locationService.startTracking(
        event.roomId,
        displayName: event.displayName,
        avatarUrl: event.avatarUrl,
      );
      emit(LocationTracking(roomId: event.roomId));
      debugPrint('✅ LOCATION BLOC: tracking started → ${event.roomId}');
    } catch (e) {
      debugPrint('❌ LOCATION BLOC: tracking failed → $e');
      emit(LocationError(e.toString()));
    }
  }

  Future<void> _onTrackingStopped(
    LocationTrackingStopped event,
    Emitter<LocationState> emit,
  ) async {
    await _locationService.stopTracking();
    emit(const LocationStopped());
    debugPrint('✅ LOCATION BLOC: tracking stopped');
  }

  Future<void> _onSubscriptionStarted(
    LocationSubscriptionStarted event,
    Emitter<LocationState> emit,
  ) async {
    _channel = _locationService.subscribeToRoomLocations(
      roomId: event.roomId,
      onLocationUpdate: (payload) {
        add(_MemberLocationReceived(payload));
      },
    );
    debugPrint('✅ LOCATION BLOC: subscribed to ${event.roomId}');
  }

  Future<void> _onSubscriptionStopped(
    LocationSubscriptionStopped event,
    Emitter<LocationState> emit,
  ) async {
    if (_channel != null) {
      _locationService.unsubscribeFromRoom(_channel!);
      _channel = null;
    }
  }

  void _onTrackingPaused(
    LocationTrackingPaused event,
    Emitter<LocationState> emit,
  ) {
    _locationService.pauseTracking();
  }

  void _onTrackingResumed(
    LocationTrackingResumed event,
    Emitter<LocationState> emit,
  ) {
    _locationService.resumeTracking();
  }

  void _onMemberLocationReceived(
    _MemberLocationReceived event,
    Emitter<LocationState> emit,
  ) {
    if (state is LocationTracking) {
      final current = state as LocationTracking;
      final userId = event.payload['user_id'] as String?;
      if (userId == null) return;

      final updated = Map<String, Map<String, dynamic>>.from(
        current.memberLocations,
      );
      updated[userId] = event.payload;

      emit(LocationTracking(
        roomId: current.roomId,
        memberLocations: updated,
      ));
    }
  }

  @override
  Future<void> close() async {
    // DO NOT call stopTracking() here!
    // When the user swipes the app away or Android kills the process,
    // Bloc.close() is called. Tracking must continue via the foreground service.
    // Tracking is only stopped explicitly by the user (LocationTrackingStopped event).
    if (_channel != null) {
      _locationService.unsubscribeFromRoom(_channel!);
    }
    return super.close();
  }
}