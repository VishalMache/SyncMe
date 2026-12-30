import 'dart:async';
import 'dart:ui' as ui;
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/nearby_service.dart';
import '../../../core/services/room_channel_service.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../../core/widgets/lake.dart';
import '../model/pin_state.dart';
import '../model/room_member_model.dart';
import '../model/shared_pin_model.dart';
import '../repository/pin_repository.dart';
import '../repository/room_repository.dart';

// ── Events ────────────────────────────────────────────────────────────────────

abstract class MapEvent extends Equatable {
  const MapEvent();
  @override
  List<Object?> get props => [];
}

class MapOpened extends MapEvent {
  final String roomId;
  const MapOpened(this.roomId);
  @override
  List<Object?> get props => [roomId];
}

class MapCameraFollowToggled extends MapEvent {
  const MapCameraFollowToggled();
}

/// Feed the current member list into MapBloc so markers can show name + avatar.
class MapMembersUpdated extends MapEvent {
  final List<RoomMemberModel> members;
  const MapMembersUpdated(this.members);
  @override
  List<Object?> get props => [members];
}

class _Signalled extends MapEvent {
  final RoomSignal signal;
  const _Signalled(this.signal);
}

/// Time has passed, so members may have become offline.
class _ClockTicked extends MapEvent {
  const _ClockTicked();
}

class MapMyLocationInitialized extends MapEvent {
  final LatLng latLng;
  const MapMyLocationInitialized(this.latLng);
  @override
  List<Object?> get props => [latLng];
}

// ── Pin Events ────────────────────────────────────────────────────────────────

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
  final Map<String, Marker> pinMarkers;    // pinId → pin Marker
  final Map<String, SharedPinModel> pins;  // pinId → model

  const MapState({
    this.markers = const {},
    this.rawLocations = const {},
    this.followMyLocation = true,
    this.myLatLng,
    this.pinMarkers = const {},
    this.pins = const {},
  });

  int get pinCount => pins.length;

  /// Members whose position is up to date.
  int get liveCount => rawLocations.values
      .where((p) => !PinStateX.isStale(p as Map<String, dynamic>))
      .length;

  /// Members who need help, by user id.
  Iterable<String> get inDanger => rawLocations.entries
      .where((e) => (e.value as Map)['is_sos'] == true)
      .map((e) => e.key);

  MapState copyWith({
    Map<String, Marker>? markers,
    Map<String, dynamic>? rawLocations,
    bool? followMyLocation,
    LatLng? myLatLng,
    Map<String, Marker>? pinMarkers,
    Map<String, SharedPinModel>? pins,
  }) {
    return MapState(
      markers: markers ?? this.markers,
      rawLocations: rawLocations ?? this.rawLocations,
      followMyLocation: followMyLocation ?? this.followMyLocation,
      myLatLng: myLatLng ?? this.myLatLng,
      pinMarkers: pinMarkers ?? this.pinMarkers,
      pins: pins ?? this.pins,
    );
  }

  @override
  List<Object?> get props =>
      [markers, rawLocations, followMyLocation, myLatLng,
       pinMarkers, pins];
}

// ── Bloc ──────────────────────────────────────────────────────────────────────

class MapBloc extends Bloc<MapEvent, MapState> {
  final PinRepository _pins;
  final RoomRepository _rooms;
  final RoomChannelService _channels;
  final NearbyService _nearby;
  final TripCubit _trip;
  final List<StreamSubscription> _subs = [];
  Timer? _clock;
  late String _roomId;

  void Function(String userId)? onMemberTap;
  void Function(String pinId)? onPinTap;

  final String _currentUid = Supabase.instance.client.auth.currentUser?.id ?? '';

  // Member directory: userId → member info
  final Map<String, RoomMemberModel> _members = {};

  // Avatar image cache: avatarUrl → decoded ui.Image (avoids re-fetching)
  final Map<String, ui.Image> _avatarCache = {};

  // Finished marker images by appearance, so a move does not redraw them
  final Map<String, BitmapDescriptor> _iconCache = {};

  MapBloc({
    required PinRepository pins,
    required RoomRepository rooms,
    required RoomChannelService channels,
    required NearbyService nearby,
    required TripCubit trip,
  })  : _pins = pins,
        _rooms = rooms,
        _channels = channels,
        _nearby = nearby,
        _trip = trip,
        super(MapState(myLatLng: trip.state.position)) {
    on<MapOpened>(_onOpened);
    on<_Signalled>(_onSignal);
    on<_ClockTicked>((e, emit) => _render(state.rawLocations.keys, emit));
    on<MapMembersUpdated>((e, emit) async {
      _members
        ..clear()
        ..addEntries(e.members.map((m) => MapEntry(m.userId, m)));
      await _render(state.rawLocations.keys, emit);
    });
    on<MapCameraFollowToggled>((e, emit) =>
        emit(state.copyWith(followMyLocation: !state.followMyLocation)));
    on<MapMyLocationInitialized>(
        (e, emit) => emit(state.copyWith(myLatLng: e.latLng)));
    on<MapPinAdded>((e, emit) => _showPins({...state.pins, e.pin.id: e.pin}, emit));
    on<MapPinRemoved>(
        (e, emit) => _showPins({...state.pins}..remove(e.pinId), emit));
  }

  Future<void> _onOpened(MapOpened event, Emitter<MapState> emit) async {
    _roomId = event.roomId;
    _subs.add(_channels.watch(_roomId).listen((s) => add(_Signalled(s))));
    _subs.add(_nearby.locationUpdates
        .where((_) => _trip.state.isSharing(_roomId))
        .listen((p) => add(_Signalled(RoomSignal('location_update', p)))));
    _subs.add(_trip.stream
        .where((t) => t.position != null && t.position != state.myLatLng)
        .listen((t) => add(MapMyLocationInitialized(t.position!))));
    _clock = Timer.periodic(
        const Duration(seconds: 20), (_) => add(const _ClockTicked()));
    await _loadAll(emit);
  }

  Future<void> _loadAll(Emitter<MapState> emit) async {
    try {
      final positions = await _rooms.getPositions(_roomId);
      final known = {for (final p in positions) p['user_id'] as String};
      final merged = {...state.rawLocations}
        // Someone the server no longer lists has stopped sharing.
        ..removeWhere((id, _) => !known.contains(id));
      for (final p in positions) {
        final id = p['user_id'] as String;
        final old = merged[id] as Map<String, dynamic>?;
        if (old == null || _time(old).isBefore(_time(p))) merged[id] = p;
      }
      emit(state.copyWith(rawLocations: merged));
      await _render(merged.keys, emit);
      final pins = await _pins.getPins(_roomId);
      _showPins({for (final p in pins) p.id: p}, emit);
    } catch (e) {
      debugPrint('Map data did not load, waiting for a connection: $e');
    }
  }

  static DateTime _time(Map<String, dynamic> p) =>
      DateTime.tryParse(p['timestamp'] as String? ?? '') ?? DateTime(2000);

  Future<void> _onSignal(_Signalled event, Emitter<MapState> emit) async {
    final data = event.signal.data;
    final userId = data['user_id'] as String?;
    switch (event.signal.name) {
      case 'connected':
        await _loadAll(emit);
      case 'location_update' when userId != null:
        final old = state.rawLocations[userId] as Map<String, dynamic>?;
        emit(state.copyWith(rawLocations: {
          ...state.rawLocations,
          userId: {
            ...?old,
            for (final e in data.entries)
              if (e.value != null) e.key: e.value,
            // Time of arrival, so a phone with a wrong clock cannot make
            // everybody look offline.
            'timestamp': DateTime.now().toUtc().toIso8601String(),
          },
        }));
        await _render([userId], emit);
      case 'location_stopped' when userId != null:
        _remove(userId, emit);
      case 'members_changed' when userId != null && data['left'] == true:
        _remove(userId, emit);
      case 'pin_changed':
        final pin =
            SharedPinModel.fromJson(Map<String, dynamic>.from(data['pin'] as Map));
        add(pin.isActive ? MapPinAdded(pin) : MapPinRemoved(pin.id));
    }
  }

  void _remove(String userId, Emitter<MapState> emit) => emit(state.copyWith(
        rawLocations: {...state.rawLocations}..remove(userId),
        markers: {...state.markers}..remove(userId),
      ));

  /// Draws the markers of [userIds]. The map shows the user's own position itself.
  Future<void> _render(Iterable<String> userIds, Emitter<MapState> emit) async {
    final drawn = <String, Marker>{};
    for (final id in userIds.toList()) {
      final payload = state.rawLocations[id] as Map<String, dynamic>?;
      final lat = (payload?['latitude'] as num?)?.toDouble();
      final lng = (payload?['longitude'] as num?)?.toDouble();
      if (id == _currentUid || lat == null || lng == null) continue;
      try {
        drawn[id] = await _buildMarker(
            userId: id, latLng: LatLng(lat, lng), payload: payload!);
      } catch (e) {
        debugPrint('Marker of $id could not be drawn: $e');
      }
    }
    // Read the state again: others may have moved or left while drawing.
    emit(state.copyWith(markers: {
      for (final e in {...state.markers, ...drawn}.entries)
        if (state.rawLocations.containsKey(e.key)) e.key: e.value,
    }));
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
    final batteryPct = (payload['battery_pct'] as num?)?.toInt() ?? 100;

    final pinState = PinStateX.from(
      payload: payload,
      currentUid: _currentUid,
    );

    final look = '$displayName|$avatarUrl|$pinState|$isPaused|$isSos|'
        '${batteryPct <= 20 ? 0 : batteryPct <= 50 ? 1 : 2}';
    final icon = _iconCache[look] ??= await _buildMarkerBitmap(
      displayName: displayName,
      avatarUrl: avatarUrl,
      fallback: LakeArt.avatar(userId),
      pinState: pinState,
      isPaused: isPaused,
      isSos: isSos,
      batteryPct: batteryPct,
    );

    return Marker(
      markerId: MarkerId(userId),
      position: latLng,
      icon: icon,
      // The tip of the pointer under the photo marks the position.
      anchor: const Offset(0.5, 75 / 120),
      zIndexInt: pinState == PinState.self
          ? 3
          : pinState == PinState.sos
              ? 2
              : 1,
      onTap: () => onMemberTap?.call(userId),
    );
  }

  // ── Ring colour per pin state ─────────────────────────────────────────────
  // Red is only for SOS. A low battery is amber with a small red dot.
  Color _ringColor(PinState state, bool isPaused, int batteryPct) {
    switch (state) {
      case PinState.self:
        return AppColors.primary;
      case PinState.sos:
        return AppColors.error;
      case PinState.offline:
        return const Color(0xFF9AA1A9);
      case PinState.other:
        if (isPaused) return const Color(0xFF6B7280);
        if (batteryPct <= 20) return const Color(0xFFF39C12);
        return AppColors.success;
    }
  }

  // ── Draw full marker bitmap via dart:ui canvas ────────────────────────────
  // Photo in a coloured ring, a white pointer, and a white name label.
  Future<BitmapDescriptor> _buildMarkerBitmap({
    required String displayName,
    String? avatarUrl,
    required String fallback,
    required PinState pinState,
    required bool isPaused,
    required bool isSos,
    required int batteryPct,
  }) async {
    const double canvasW = 132.0;
    const double canvasH = 120.0;
    const double avatarR = 28.0;
    const double ringW = 3.5;
    const double avatarCx = canvasW / 2;
    const double avatarCy = avatarR + ringW + 2;
    const double labelPaddingH = 10.0;
    const double labelH = 34.0;
    const double labelFontSize = 20.0;
    const double tipY = 75.0;
    const double labelTop = 79.0;

    final ring = _ringColor(pinState, isPaused, batteryPct);

    // ── 1. Label text ────────────────────────────────────────────────────────
    final labelText = _labelText(displayName, pinState, isPaused);
    final tp = TextPainter(
      text: TextSpan(
        text: labelText,
        style: TextStyle(
          fontFamily: AppTextStyles.title,
          color: pinState == PinState.sos ? AppColors.error : AppColors.onSurface,
          fontSize: labelFontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: canvasW - labelPaddingH * 2);

    final labelW = tp.width + labelPaddingH * 2;
    final labelLeft = (canvasW - labelW) / 2;
    final labelRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(labelLeft, labelTop, labelW, labelH),
      const Radius.circular(10),
    );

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
    // No photo: one of the illustrated faces of the app.
    if (avatarImage == null) {
      avatarImage = _avatarCache[fallback];
      if (avatarImage == null) {
        try {
          final data = await rootBundle.load(fallback);
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
            targetWidth: (avatarR * 2).toInt(),
            targetHeight: (avatarR * 2).toInt(),
          );
          avatarImage = (await codec.getNextFrame()).image;
          _avatarCache[fallback] = avatarImage;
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

    // White pointer under the photo.
    canvas.drawPath(
      Path()
        ..moveTo(avatarCx - 9, avatarCy + avatarR)
        ..lineTo(avatarCx + 9, avatarCy + avatarR)
        ..lineTo(avatarCx, tipY)
        ..close(),
      Paint()..color = Colors.white,
    );

    // White disc with the coloured ring. The ring is dashed for offline.
    canvas.drawCircle(
        Offset(avatarCx, avatarCy), avatarR + ringW, Paint()..color = Colors.white);
    if (pinState == PinState.offline) {
      _drawDashedCircle(
          canvas, Offset(avatarCx, avatarCy), avatarR + ringW / 2, ring, ringW);
    } else {
      canvas.drawCircle(
        Offset(avatarCx, avatarCy),
        avatarR + ringW / 2,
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
          center: Offset(avatarCx, avatarCy), radius: avatarR - 1.5)));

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

    // Small red dot: battery at 20% or less.
    if (pinState == PinState.other && batteryPct <= 20) {
      final dot = Offset(avatarCx + avatarR * 0.75, avatarCy - avatarR * 0.75);
      canvas.drawCircle(dot, 8, Paint()..color = Colors.white);
      canvas.drawCircle(dot, 5.5, Paint()..color = AppColors.error);
    }

    // White name label.
    canvas.drawRRect(
      labelRect.shift(const Offset(0, 2)),
      Paint()
        ..color = Colors.black.withAlpha(40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawRRect(labelRect, Paint()..color = Colors.white);
    tp.paint(canvas,
        Offset(labelLeft + labelPaddingH, labelTop + (labelH - tp.height) / 2));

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
    return name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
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

  // ── Pins ──────────────────────────────────────────────────────────────────

  void _showPins(Map<String, SharedPinModel> pins, Emitter<MapState> emit) =>
      emit(state.copyWith(
        pins: pins,
        pinMarkers: {for (final p in pins.values) p.id: _buildPinMarker(p)},
      ));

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
      onTap: () => onPinTap?.call(pin.id),
    );
  }

  @override
  Future<void> close() {
    _clock?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    return super.close();
  }
}
