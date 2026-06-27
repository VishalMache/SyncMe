import 'dart:async';
import 'dart:ui' as ui;
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/location_service.dart';
import '../model/pin_state.dart';
import '../model/room_member_model.dart';
import '../model/shared_pin_model.dart';
import '../repository/pin_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class MapEvent extends Equatable {
  const MapEvent();
  @override
  List<Object?> get props => [];
}

class MapSubscriptionStarted extends MapEvent {
  final String roomId;
  const MapSubscriptionStarted(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class MapSubscriptionStopped extends MapEvent {
  const MapSubscriptionStopped();
}

class MapCameraFollowToggled extends MapEvent {
  const MapCameraFollowToggled();
}

class MapPauseToggled extends MapEvent {
  const MapPauseToggled();
}

class MapSosToggled extends MapEvent {
  const MapSosToggled();
}

/// Feed the current member list into MapBloc so markers can show name + avatar.
class MapMembersUpdated extends MapEvent {
  final List<RoomMemberModel> members;
  const MapMembersUpdated(this.members);
  @override
  List<Object?> get props => [members];
}

class _LocationUpdateReceived extends MapEvent {
  final Map<String, dynamic> payload;
  const _LocationUpdateReceived(this.payload);
  @override
  List<Object?> get props => [payload];
}

class MapMyLocationInitialized extends MapEvent {
  final LatLng latLng;
  const MapMyLocationInitialized(this.latLng);
  @override
  List<Object?> get props => [latLng];
}

// ── Pin Events ────────────────────────────────────────────────────────────────

class MapPinSubscriptionStarted extends MapEvent {
  final String roomId;
  const MapPinSubscriptionStarted(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class MapPinSubscriptionStopped extends MapEvent {
  const MapPinSubscriptionStopped();
}

class MapPinsLoaded extends MapEvent {
  final List<SharedPinModel> pins;
  const MapPinsLoaded(this.pins);
  @override
  List<Object?> get props => [pins];
}

class MapPinAdded extends MapEvent {
  final SharedPinModel pin;
  const MapPinAdded(this.pin);
  @override
  List<Object?> get props => [pin];
}

class MapPinRemoved extends MapEvent {
  final String pinId;
  const MapPinRemoved(this.pinId);
  @override
  List<Object?> get props => [pinId];
}

// ── States ────────────────────────────────────────────────────────────────────

class MapState extends Equatable {
  final Map<String, Marker> markers;       // userId → member Marker
  final Map<String, dynamic> rawLocations; // userId → payload
  final bool followMyLocation;
  final LatLng? myLatLng;
  final bool isPaused;
  final bool isSos;
  final Map<String, Marker> pinMarkers;    // pinId → pin Marker
  final Map<String, SharedPinModel> pins;  // pinId → model
  final int knownMemberCount;              // seeded from RoomLoaded.members

  const MapState({
    this.markers = const {},
    this.rawLocations = const {},
    this.followMyLocation = true,
    this.myLatLng,
    this.isPaused = false,
    this.isSos = false,
    this.pinMarkers = const {},
    this.pins = const {},
    this.knownMemberCount = 0,
  });

  int get pinCount => pins.length;

  int get liveCount => rawLocations.isNotEmpty 
      ? rawLocations.length 
      : knownMemberCount;

  MapState copyWith({
    Map<String, Marker>? markers,
    Map<String, dynamic>? rawLocations,
    bool? followMyLocation,
    LatLng? myLatLng,
    bool? isPaused,
    bool? isSos,
    Map<String, Marker>? pinMarkers,
    Map<String, SharedPinModel>? pins,
    int? knownMemberCount,
  }) {
    return MapState(
      markers: markers ?? this.markers,
      rawLocations: rawLocations ?? this.rawLocations,
      followMyLocation: followMyLocation ?? this.followMyLocation,
      myLatLng: myLatLng ?? this.myLatLng,
      isPaused: isPaused ?? this.isPaused,
      isSos: isSos ?? this.isSos,
      pinMarkers: pinMarkers ?? this.pinMarkers,
      pins: pins ?? this.pins,
      knownMemberCount: knownMemberCount ?? this.knownMemberCount,
    );
  }

  @override
  List<Object?> get props =>
      [markers, rawLocations, followMyLocation, myLatLng, isPaused, isSos,
       pinMarkers, pins, knownMemberCount];
}

// ── Bloc ──────────────────────────────────────────────────────────────────────

class MapBloc extends Bloc<MapEvent, MapState> {
  final LocationService _locationService;
  final PinRepository _pinRepository;
  RealtimeChannel? _channel;
  RealtimeChannel? _pinChannel;

  // Read uid lazily — auth may not be ready at bloc construction time
  String get _currentUid =>
      Supabase.instance.client.auth.currentUser?.id ?? '';

  // Member directory: userId → member info
  final Map<String, RoomMemberModel> _members = {};

  // Avatar image cache: avatarUrl → decoded ui.Image (avoids re-fetching)
  final Map<String, ui.Image> _avatarCache = {};

  MapBloc({
    required LocationService locationService,
    required PinRepository pinRepository,
  })  : _locationService = locationService,
        _pinRepository = pinRepository,
        super(const MapState()) {
    on<MapSubscriptionStarted>(_onSubscriptionStarted);
    on<MapSubscriptionStopped>(_onSubscriptionStopped);
    on<MapCameraFollowToggled>(_onCameraFollowToggled);
    on<MapPauseToggled>(_onPauseToggled);
    on<MapSosToggled>(_onSosToggled);
    on<MapMembersUpdated>(_onMembersUpdated);
    on<_LocationUpdateReceived>(_onLocationUpdateReceived);
    on<MapPinSubscriptionStarted>(_onPinSubscriptionStarted);
    on<MapPinSubscriptionStopped>(_onPinSubscriptionStopped);
    on<MapPinsLoaded>(_onPinsLoaded);
    on<MapPinAdded>(_onPinAdded);
    on<MapPinRemoved>(_onPinRemoved);
    on<MapMyLocationInitialized>(_onMyLocationInitialized);
  }

  Future<void> _onSubscriptionStarted(
    MapSubscriptionStarted event,
    Emitter<MapState> emit,
  ) async {
    _channel = _locationService.subscribeToRoomLocations(
      roomId: event.roomId,
      onLocationUpdate: (payload) {
        add(_LocationUpdateReceived(payload));
      },
    );
    debugPrint('✅ MAP BLOC: subscribed to ${event.roomId}');
  }

  Future<void> _onSubscriptionStopped(
    MapSubscriptionStopped event,
    Emitter<MapState> emit,
  ) async {
    if (_channel != null) {
      _locationService.unsubscribeFromRoom(_channel!);
      _channel = null;
    }
    _avatarCache.clear();
    _members.clear();
    // Preserve myLatLng so the map can center correctly on re-entry.
    // Only clear live-session data (markers, rawLocations).
    emit(state.copyWith(
      markers: const {},
      rawLocations: const {},
      followMyLocation: true,
      isPaused: false,
      isSos: false,
      knownMemberCount: 0,
    ));
  }

  void _onCameraFollowToggled(
    MapCameraFollowToggled event,
    Emitter<MapState> emit,
  ) {
    emit(state.copyWith(followMyLocation: !state.followMyLocation));
  }

  Future<void> _onPauseToggled(
    MapPauseToggled event,
    Emitter<MapState> emit,
  ) async {
    final nowPaused = !state.isPaused;
    if (nowPaused) {
      _locationService.pauseTracking();
    } else {
      _locationService.resumeTracking();
    }
    emit(state.copyWith(isPaused: nowPaused));
  }

  Future<void> _onSosToggled(
    MapSosToggled event,
    Emitter<MapState> emit,
  ) async {
    final nowSos = !state.isSos;
    if (nowSos) {
      _locationService.startSos();
    } else {
      _locationService.stopSos();
    }
    emit(state.copyWith(isSos: nowSos));
  }

  /// Sync member directory. Re-render existing markers so names/avatars update.
  Future<void> _onMembersUpdated(
    MapMembersUpdated event,
    Emitter<MapState> emit,
  ) async {
    _members
      ..clear()
      ..addEntries(event.members.map((m) => MapEntry(m.userId, m)));

    // Update known member count immediately
    final updatedState = state.copyWith(knownMemberCount: event.members.length);

    if (updatedState.rawLocations.isEmpty) {
      emit(updatedState);
      return;
    }

    final updatedMarkers = Map<String, Marker>.from(updatedState.markers);
    for (final entry in updatedState.rawLocations.entries) {
      final userId = entry.key;
      final payload = entry.value as Map<String, dynamic>;
      final lat = (payload['latitude'] as num?)?.toDouble();
      final lng = (payload['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;
      
      if (userId == _currentUid) {
        updatedMarkers.remove(userId);
        continue;
      }

      try {
        updatedMarkers[userId] = await _buildMarker(
          userId: userId,
          latLng: LatLng(lat, lng),
          payload: payload,
        );
      } catch (e) {
        debugPrint('❌ MAP: marker refresh failed for $userId → $e');
      }
    }
    emit(updatedState.copyWith(markers: updatedMarkers));
  }

  void _onMyLocationInitialized(
    MapMyLocationInitialized event,
    Emitter<MapState> emit,
  ) {
    emit(state.copyWith(myLatLng: event.latLng));
  }

  Future<void> _onLocationUpdateReceived(
    _LocationUpdateReceived event,
    Emitter<MapState> emit,
  ) async {
    final payload = event.payload;
    final userId = payload['user_id'] as String?;
    if (userId == null) return;

    final lat = (payload['latitude'] as num?)?.toDouble();
    final lng = (payload['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return;

    final latLng = LatLng(lat, lng);

    final updatedMarkers = Map<String, Marker>.from(state.markers);

    if (userId != _currentUid) {
      try {
        final marker = await _buildMarker(
          userId: userId,
          latLng: latLng,
          payload: payload,
        );
        updatedMarkers[userId] = marker;
      } catch (e) {
        debugPrint('❌ MAP: marker build failed for $userId → $e');
        return;
      }
    } else {
      updatedMarkers.remove(userId);
    }

    final updatedLocations = Map<String, dynamic>.from(state.rawLocations);
    updatedLocations[userId] = payload;

    final myLatLng = userId == _currentUid ? latLng : state.myLatLng;

    emit(state.copyWith(
      markers: updatedMarkers,
      rawLocations: updatedLocations,
      myLatLng: myLatLng,
    ));
  }

  // ── Build a single Marker ─────────────────────────────────────────────────
  Future<Marker> _buildMarker({
    required String userId,
    required LatLng latLng,
    required Map<String, dynamic> payload,
  }) async {
    final member = _members[userId];
    // Prefer RoomBloc member data, then fall back to what the user
    // broadcast in their own payload, then a last-resort label.
    final displayName = member?.displayName?.trim().isNotEmpty == true
        ? member!.displayName!
        : (payload['display_name'] as String?)?.trim().isNotEmpty == true
            ? (payload['display_name'] as String)
            : (userId == _currentUid ? 'You' : 'Member');
    final avatarUrl = member?.avatarUrl ?? payload['avatar_url'] as String?;
    final isPaused = payload['is_paused'] as bool? ?? false;
    final isSos = payload['is_sos'] as bool? ?? false;
    final batteryPct = payload['battery_pct'] as int? ?? 100;

    final pinState = PinStateX.from(
      payload: payload,
      currentUid: _currentUid,
    );

    final icon = await _buildMarkerBitmap(
      displayName: displayName,
      avatarUrl: avatarUrl,
      pinState: pinState,
      isPaused: isPaused,
      isSos: isSos,
      batteryPct: batteryPct,
    );

    return Marker(
      markerId: MarkerId(userId),
      position: latLng,
      icon: icon,
      anchor: const Offset(0.5, 0.85),
      zIndexInt: pinState == PinState.self
          ? 3
          : pinState == PinState.sos
              ? 2
              : 1,
      onTap: () => _locationService.onMarkerTap?.call(userId),
    );
  }

  // ── Ring colour per pin state ─────────────────────────────────────────────
  Color _ringColor(PinState state, bool isPaused, int batteryPct) {
    switch (state) {
      case PinState.self:
        return const Color(0xFFFF8A65); // orange
      case PinState.sos:
        return const Color(0xFFC0392B); // red
      case PinState.offline:
        return const Color(0xFF95A5A6); // grey
      case PinState.other:
        if (isPaused) return const Color(0xFF7F8C8D); // dark grey
        if (batteryPct <= 20) return const Color(0xFFC0392B); // red
        if (batteryPct <= 50) return const Color(0xFFF39C12); // yellow
        return const Color(0xFF27AE60); // green
    }
  }

  // ── Draw full marker bitmap via dart:ui canvas ────────────────────────────
  Future<BitmapDescriptor> _buildMarkerBitmap({
    required String displayName,
    String? avatarUrl,
    required PinState pinState,
    required bool isPaused,
    required bool isSos,
    required int batteryPct,
  }) async {
    const double canvasW = 120.0;
    const double avatarR = 28.0;
    const double ringW = 3.5;
    const double avatarCx = canvasW / 2;
    const double avatarCy = avatarR + ringW + 2;
    const double labelPaddingH = 10.0;
    const double labelPaddingV = 5.0;
    const double labelFontSize = 20.0;
    const double tailH = 10.0;

    final ring = _ringColor(pinState, isPaused, batteryPct);

    // ── 1. Label text ────────────────────────────────────────────────────────
    final labelText = _labelText(displayName, pinState, isPaused);
    final tp = TextPainter(
      text: TextSpan(
        text: labelText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: labelFontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final labelW = tp.width + labelPaddingH * 2;
    final labelH = tp.height + labelPaddingV * 2;
    final labelTop = avatarCy + avatarR + ringW + 6;
    final labelLeft = (canvasW - labelW) / 2;
    final labelRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(labelLeft, labelTop, labelW, labelH),
      const Radius.circular(8),
    );
    final canvasH = labelTop + labelH + tailH + 4;

    // ── 2. Resolve avatar image ──────────────────────────────────────────────
    ui.Image? avatarImage;
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      avatarImage = _avatarCache[avatarUrl];
      if (avatarImage == null) {
        try {
          final resp = await http.get(Uri.parse(avatarUrl))
              .timeout(const Duration(seconds: 5));
          if (resp.statusCode == 200) {
            final codec = await ui.instantiateImageCodec(
              resp.bodyBytes,
              targetWidth: (avatarR * 2).toInt(),
              targetHeight: (avatarR * 2).toInt(),
            );
            final frame = await codec.getNextFrame();
            avatarImage = frame.image;
            _avatarCache[avatarUrl] = avatarImage;
          }
        } catch (_) {}
      }
    }

    // ── 3. Draw ──────────────────────────────────────────────────────────────
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Shadow
    canvas.drawCircle(
      Offset(avatarCx, avatarCy + 3),
      avatarR + ringW,
      Paint()
        ..color = Colors.black.withAlpha(50)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // SOS outer pulsing ring (extra wide ring)
    if (pinState == PinState.sos) {
      canvas.drawCircle(
        Offset(avatarCx, avatarCy),
        avatarR + ringW + 6,
        Paint()
          ..color = const Color(0xFFC0392B).withAlpha(80)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6,
      );
    }

    // White fill
    canvas.drawCircle(
      Offset(avatarCx, avatarCy),
      avatarR,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    // Coloured ring — dashed for offline
    if (pinState == PinState.offline) {
      _drawDashedCircle(canvas, Offset(avatarCx, avatarCy), avatarR, ring, ringW);
    } else {
      canvas.drawCircle(
        Offset(avatarCx, avatarCy),
        avatarR,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringW,
      );
    }

    // Avatar content (clipped)
    canvas.save();
    canvas.clipPath(Path()
      ..addOval(Rect.fromCircle(
          center: Offset(avatarCx, avatarCy), radius: avatarR - 0.5)));

    if (pinState == PinState.sos) {
      // SOS: red fill with "!" in white
      canvas.drawRect(
        Rect.fromCircle(center: Offset(avatarCx, avatarCy), radius: avatarR),
        Paint()..color = const Color(0xFFC0392B),
      );
      _drawText(canvas, '!', 28, Colors.white, avatarCx, avatarCy);
    } else if (avatarImage != null) {
      final src = Rect.fromLTWH(
          0, 0, avatarImage.width.toDouble(), avatarImage.height.toDouble());
      final dst = Rect.fromCircle(
          center: Offset(avatarCx, avatarCy), radius: avatarR - 0.5);
      canvas.drawImageRect(avatarImage, src, dst, Paint());
    } else {
      // Initials fallback
      canvas.drawRect(
        Rect.fromCircle(center: Offset(avatarCx, avatarCy), radius: avatarR),
        Paint()..color = ring,
      );
      _drawText(canvas, _initials(displayName), 22, Colors.white, avatarCx, avatarCy);
    }
    canvas.restore();

    // Battery indicator bottom-right (only for non-self, non-offline, non-SOS)
    if (pinState == PinState.other && batteryPct <= 20) {
      canvas.drawCircle(
        Offset(avatarCx + avatarR * 0.65, avatarCy - avatarR * 0.65),
        5,
        Paint()..color = const Color(0xFFC0392B),
      );
    }

    // Label pill shadow
    canvas.drawRRect(
      labelRect.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withAlpha(40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    // Label pill
    canvas.drawRRect(labelRect, Paint()..color = ring);
    // Label text
    tp.paint(canvas, Offset(labelLeft + labelPaddingH, labelTop + labelPaddingV));

    // Pointer tail
    canvas.drawPath(
      Path()
        ..moveTo(avatarCx - 7, labelTop + labelH)
        ..lineTo(avatarCx + 7, labelTop + labelH)
        ..lineTo(avatarCx, labelTop + labelH + tailH)
        ..close(),
      Paint()..color = ring,
    );

    // ── 4. Rasterise ────────────────────────────────────────────────────────
    final picture = recorder.endRecording();
    final image = await picture.toImage(canvasW.toInt(), canvasH.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);

    return BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: canvasW / 2,
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _labelText(String displayName, PinState state, bool isPaused) {
    if (state == PinState.sos) return 'SOS';
    if (state == PinState.offline) return 'Offline';
    if (state == PinState.self) return 'You';
    if (isPaused) return 'Paused';
    final first = displayName.split(' ').first;
    return first.length > 10 ? '${first.substring(0, 9)}…' : first;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  void _drawText(Canvas canvas, String text, double fontSize, Color color,
      double cx, double cy) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: TextStyle(
              color: color, fontSize: fontSize, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
  }

  void _drawDashedCircle(Canvas canvas, Offset center, double radius,
      Color color, double strokeWidth) {
    const dashCount = 12;
    const dashAngle = 2 * 3.14159 / dashCount;
    const gapFraction = 0.4;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < dashCount; i++) {
      final startAngle = dashAngle * i;
      final sweepAngle = dashAngle * (1 - gapFraction);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
    }
  }

  // ── Pin handlers ──────────────────────────────────────────────────────────

  Future<void> _onPinSubscriptionStarted(
    MapPinSubscriptionStarted event,
    Emitter<MapState> emit,
  ) async {
    _pinChannel = _pinRepository.subscribeToRoomPins(
      roomId: event.roomId,
      onAdd: (pin) => add(MapPinAdded(pin)),
      onRemove: (pinId) => add(MapPinRemoved(pinId)),
    );
    debugPrint('✅ MAP BLOC: subscribed to pins for ${event.roomId}');
  }

  Future<void> _onPinSubscriptionStopped(
    MapPinSubscriptionStopped event,
    Emitter<MapState> emit,
  ) async {
    if (_pinChannel != null) {
      _pinRepository.unsubscribe(_pinChannel!);
      _pinChannel = null;
    }
    emit(state.copyWith(pinMarkers: {}, pins: {}));
  }

  Future<void> _onPinsLoaded(
    MapPinsLoaded event,
    Emitter<MapState> emit,
  ) async {
    final pinMarkers = <String, Marker>{};
    final pins = <String, SharedPinModel>{};
    for (final pin in event.pins) {
      pins[pin.id] = pin;
      pinMarkers[pin.id] = _buildPinMarker(pin);
    }
    emit(state.copyWith(pinMarkers: pinMarkers, pins: pins));
  }

  Future<void> _onPinAdded(
    MapPinAdded event,
    Emitter<MapState> emit,
  ) async {
    final pin = event.pin;
    final updatedPins = Map<String, SharedPinModel>.from(state.pins);
    final updatedPinMarkers = Map<String, Marker>.from(state.pinMarkers);
    updatedPins[pin.id] = pin;
    updatedPinMarkers[pin.id] = _buildPinMarker(pin);
    emit(state.copyWith(pinMarkers: updatedPinMarkers, pins: updatedPins));
    debugPrint('📍 MAP BLOC: pin added → ${pin.id}');
  }

  void _onPinRemoved(
    MapPinRemoved event,
    Emitter<MapState> emit,
  ) {
    final updatedPins = Map<String, SharedPinModel>.from(state.pins)
      ..remove(event.pinId);
    final updatedPinMarkers = Map<String, Marker>.from(state.pinMarkers)
      ..remove(event.pinId);
    emit(state.copyWith(pinMarkers: updatedPinMarkers, pins: updatedPins));
    debugPrint('🗑️ MAP BLOC: pin removed → ${event.pinId}');
  }

  // ── Build a pin Marker ────────────────────────────────────────────────────
  Marker _buildPinMarker(SharedPinModel pin) {
    final color = switch (pin.type) {
      'meetup' => BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      'danger' => BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
      _ => BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
    };

    return Marker(
      markerId: MarkerId('pin_${pin.id}'),
      position: LatLng(pin.latitude, pin.longitude),
      icon: color,
      infoWindow: InfoWindow(
        title: pin.label,
        snippet: pin.note,
      ),
      onTap: () => _locationService.onPinTap?.call(pin.id),
    );
  }

  @override
  Future<void> close() async {
    if (_channel != null) {
      _locationService.unsubscribeFromRoom(_channel!);
    }
    if (_pinChannel != null) {
      _pinRepository.unsubscribe(_pinChannel!);
    }
    _avatarCache.clear();
    return super.close();
  }
}
