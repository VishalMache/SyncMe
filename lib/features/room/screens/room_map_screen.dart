import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/router/app_router.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../../core/trip/trip_engine.dart' show Link;
import '../../../core/widgets/network_status_banner.dart';
import '../../sos/bloc/sos_bloc.dart';
import '../bloc/map_bloc.dart';
import '../bloc/room_bloc.dart';
import '../model/room_member_model.dart';
import '../model/room_model.dart';
import '../widgets/call_emergency.dart';
import '../widgets/drop_pin_sheet.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/pin_detail_sheet.dart';
import '../widgets/share_location.dart';
import '../widgets/sos_button_widget.dart';

class RoomMapScreen extends StatefulWidget {
  final String roomId;
  const RoomMapScreen({super.key, required this.roomId});

  @override
  State<RoomMapScreen> createState() => _RoomMapScreenState();
}

class _RoomMapScreenState extends State<RoomMapScreen> {
  static const _zoom = 15.0;

  GoogleMapController? _controller;
  String? _mapStyle;
  late final MapBloc _map = context.read<MapBloc>();
  late final RoomBloc _rooms = context.read<RoomBloc>();
  late final TripCubit _trip = context.read<TripCubit>();
  bool _opened = false;

  String get _me => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _map
      ..onMemberTap = _showMember
      ..onPinTap = _showPin;
    _rooms.add(RoomLoadRequested(widget.roomId));
    rootBundle.loadString('assets/map_style_silver.json').then((style) {
      if (mounted) setState(() => _mapStyle = style);
    });
  }

  @override
  void dispose() {
    _map
      ..onMemberTap = null
      ..onPinTap = null;
    _controller?.dispose();
    super.dispose();
  }

  void _onRoom(BuildContext context, RoomState state) {
    if (state is RoomEnded) {
      if (ModalRoute.of(context)?.isCurrent == true) _openHistory(state.room);
      return;
    }
    if (state is! RoomLoaded) return;
    // A push notification can open the map of a room that is not live.
    if (state.room.status != RoomStatus.active || !state.isMember(_me)) {
      if (ModalRoute.of(context)?.isCurrent == true) {
        context.openFromHome('/room/${widget.roomId}');
      }
      return;
    }
    _map.add(MapMembersUpdated(state.members));
    if (_opened) return;
    _opened = true;
    _map.add(MapOpened(widget.roomId));
    _shareUnlessStopped(state.room);
  }

  /// Opening the map starts sharing, except after the user tapped Stop here.
  Future<void> _shareUnlessStopped(RoomModel room) async {
    final stopped = await _trip.store.stoppedRoom() == room.id;
    if (!stopped && mounted) await startSharing(context, room);
    if (_map.isClosed || _map.state.myLatLng != null) return;
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null && !_map.isClosed) {
        _map.add(MapMyLocationInitialized(LatLng(last.latitude, last.longitude)));
      }
    } catch (_) {
      // Without permission the map shows the other members.
    }
  }

  void _openHistory(RoomModel room) => context.openFromHome(
      '/room/${room.id}/history?roomName=${Uri.encodeComponent(room.name)}');

  void _showMember(String userId) {
    final payload = _map.state.rawLocations[userId] as Map<String, dynamic>?;
    if (!mounted || payload == null) return;
    final state = _rooms.state;
    MemberDetailSheet.show(
      context,
      member: state is RoomLoaded
          ? state.members.where((m) => m.userId == userId).firstOrNull
          : null,
      payload: payload,
      myLatLng: _map.state.myLatLng,
    );
  }

  void _showPin(String pinId) {
    final pin = _map.state.pins[pinId];
    if (!mounted || pin == null) return;
    final state = _rooms.state;
    PinDetailSheet.show(context,
        pin: pin, roomCreatorId: state is RoomLoaded ? state.room.createdBy : '');
  }

  void _moveTo(LatLng target) =>
      _controller?.animateCamera(CameraUpdate.newLatLngZoom(target, _zoom));

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<MapBloc, MapState>(
          listenWhen: (a, b) =>
              b.followMyLocation &&
              b.myLatLng != null &&
              (a.myLatLng != b.myLatLng || !a.followMyLocation),
          listener: (context, state) => _moveTo(state.myLatLng!),
        ),
        BlocListener<RoomBloc, RoomState>(listener: _onRoom),
      ],
      child: BlocBuilder<RoomBloc, RoomState>(
        buildWhen: (_, state) =>
            state is RoomLoaded || state is RoomEnded || state is RoomError,
        builder: (context, state) => switch (state) {
          RoomLoaded(:final room) => _buildMap(context, room),
          RoomEnded(:final room) => _Message(
              text: 'This trip has ended.',
              action: 'See the route',
              onTap: () => _openHistory(room),
            ),
          RoomError(:final message) => _Message(
              text: message,
              action: 'Try again',
              onTap: () => _rooms.add(RoomLoadRequested(widget.roomId)),
            ),
          _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
        },
      ),
    );
  }

  Widget _buildMap(BuildContext context, RoomModel room) {
    final padding = MediaQuery.of(context).padding;
    final sharing =
        context.select((TripCubit trip) => trip.state.isSharing(room.id));
    return Scaffold(
      body: Stack(
        children: [
          BlocBuilder<MapBloc, MapState>(
            buildWhen: (a, b) =>
                a.markers != b.markers || a.pinMarkers != b.pinMarkers,
            builder: (context, state) => Listener(
              // Moving the map by hand must not be undone by the next position.
              onPointerMove: (_) {
                if (_map.state.followMyLocation) {
                  _map.add(const MapCameraFollowToggled());
                }
              },
              child: GoogleMap(
                style: _mapStyle,
                onMapCreated: (controller) {
                  _controller = controller;
                  final me = _map.state.myLatLng;
                  if (me != null) _moveTo(me);
                },
                initialCameraPosition: CameraPosition(
                  target: _map.state.myLatLng ??
                      state.markers.values.firstOrNull?.position ??
                      const LatLng(20, 78),
                  zoom: _map.state.myLatLng == null ? 4 : _zoom,
                ),
                markers: {...state.markers.values, ...state.pinMarkers.values},
                myLocationEnabled: sharing,
                myLocationButtonEnabled: false,
                compassEnabled: false,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
                buildingsEnabled: false,
                onLongPress: (pos) =>
                    DropPinSheet.show(context, position: pos, roomId: room.id),
              ),
            ),
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(bottom: false, child: NetworkStatusBanner()),
          ),
          Positioned(
            top: padding.top + 40,
            left: 20,
            right: 20,
            child: Column(
              children: [
                BlocSelector<MapBloc, MapState, int>(
                  selector: (state) => state.liveCount,
                  builder: (context, count) => _TopBar(
                    roomName: room.name,
                    memberCount: count,
                    onBack: () => context.canPop()
                        ? context.pop()
                        : context.go('/home'),
                  ),
                ),
                const SizedBox(height: 8),
                _buildAlerts(room),
              ],
            ),
          ),
          Positioned(
            bottom: padding.bottom + 20,
            right: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BlocSelector<MapBloc, MapState, bool>(
                  selector: (state) => state.followMyLocation,
                  builder: (context, following) => _MapControlAction(
                    label: 'Follow my position',
                    icon: Icons.my_location_rounded,
                    isActive: following,
                    onTap: () => _map.add(const MapCameraFollowToggled()),
                  ),
                ),
                const SizedBox(height: 12),
                _MapControlAction(
                  label: 'Chat',
                  icon: Icons.chat_bubble_rounded,
                  isActive: false,
                  onTap: () => context.push('/room/${room.id}/chat'),
                ),
                const SizedBox(height: 12),
                SosButtonWidget(room: room),
                if (sharing) ...[
                  const SizedBox(height: 12),
                  Builder(builder: (context) {
                    final paused = context.select(
                        (TripCubit trip) => trip.state.trip?.paused ?? false);
                    return _MapControlAction(
                      label: paused ? 'Resume sharing' : 'Pause sharing',
                      icon: paused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      isActive: paused,
                      onTap: () => _trip.setPaused(!paused),
                    );
                  }),
                ],
                if (room.createdBy == _me) ...[
                  const SizedBox(height: 12),
                  _MapControlAction(
                    label: 'End trip for everyone',
                    icon: Icons.stop_rounded,
                    isActive: false,
                    color: AppColors.error,
                    onTap: () => _confirmEnd(room),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            bottom: padding.bottom + 20,
            left: 20,
            child: _SharingControl(
              sharing: sharing,
              onStart: () => startSharing(context, room),
              onStop: () => _stopSharing(room),
            ),
          ),
        ],
      ),
    );
  }

  /// Who needs help, and whether the user's own SOS arrived.
  Widget _buildAlerts(RoomModel room) {
    final members = switch (_rooms.state) {
      RoomLoaded(:final members) => members,
      _ => const <RoomMemberModel>[],
    };
    return BlocBuilder<SosBloc, SosState>(
      builder: (context, sos) => BlocBuilder<MapBloc, MapState>(
        buildWhen: (a, b) => a.rawLocations != b.rawLocations,
        builder: (context, map) => Column(
          children: [
            if (sos.roomId == room.id && sos.phase != SosPhase.idle)
              _Alert(
                text: _ownSosText(sos),
                onCall: sos.phase == SosPhase.cancelling
                    ? null
                    : () => callEmergency(ScaffoldMessenger.of(context)),
              ),
            for (final id in map.inDanger.where((id) => id != _me))
              _Alert(
                text: '${_nameOf(members.where((m) => m.userId == id).firstOrNull)}'
                    ' needs help. Tap to see where.',
                onTap: () {
                  if (map.followMyLocation) {
                    _map.add(const MapCameraFollowToggled());
                  }
                  final marker = map.markers[id];
                  if (marker != null) _moveTo(marker.position);
                  _showMember(id);
                },
              ),
          ],
        ),
      ),
    );
  }

  static String _nameOf(RoomMemberModel? member) {
    final name = member?.displayName?.trim() ?? '';
    return name.isEmpty ? 'A member' : name;
  }

  static String _ownSosText(SosState sos) => switch (sos.phase) {
        SosPhase.sending when sos.failing =>
          'SOS NOT delivered yet. Still trying. Call emergency services directly.',
        SosPhase.sending => 'Sending your SOS...',
        SosPhase.cancelling => 'Telling your group that you are safe...',
        _ when sos.notified == 0 =>
          'Your SOS is on the map, but no phone could be notified. Call for help directly.',
        _ => 'Your SOS is active. ${sos.notified} '
            '${sos.notified == 1 ? 'person was' : 'people were'} notified.',
      };

  Future<void> _stopSharing(RoomModel room) async {
    final sos = context.read<SosBloc>().state;
    if (sos.isRaised && sos.roomId == room.id) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Your SOS is active. Cancel it before you stop sharing.')));
      return;
    }
    await _trip.stopByUser();
  }

  Future<void> _confirmEnd(RoomModel room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End trip'),
        content: const Text(
            'End this trip for all members? Nobody can restart it.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End trip'),
          ),
        ],
      ),
    );
    if (confirmed == true) _rooms.add(RoomEndRequested(room.id));
  }
}

class _Message extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;
  const _Message(
      {required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: onTap, child: Text(action)),
            ],
          ),
        ),
      );
}

class _Alert extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final VoidCallback? onCall;
  const _Alert({required this.text, this.onTap, this.onCall});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.sos_rounded, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(text,
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  if (onCall != null) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: onCall,
                      style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.error),
                      child: const Text('Call $emergencyNumber'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}

/// Shows whether this phone shares its location, and switches it.
class _SharingControl extends StatelessWidget {
  final bool sharing;
  final VoidCallback onStart;
  final VoidCallback onStop;
  const _SharingControl(
      {required this.sharing, required this.onStart, required this.onStop});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sharing)
            BlocBuilder<TripCubit, TripState>(
              builder: (context, state) => _StatusBadge(
                color: state.link == Link.online && state.trip?.paused != true
                    ? AppColors.success
                    : AppColors.warning,
                text: switch (state) {
                  TripState(trip: final trip?) when trip.paused => 'Paused',
                  TripState(link: Link.signedOut) => 'Please sign in again',
                  TripState(link: Link.offline, :final waiting) =>
                    'No connection, $waiting points saved',
                  _ => 'Your group sees you',
                },
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: sharing ? Colors.white : AppColors.primary,
              foregroundColor: sharing ? AppColors.error : Colors.white,
            ),
            onPressed: sharing ? onStop : onStart,
            icon: Icon(sharing
                ? Icons.location_off_rounded
                : Icons.share_location_rounded),
            label: Text(sharing ? 'Stop sharing' : 'Share my location'),
          ),
        ],
      );
}

class _TopBar extends StatelessWidget {
  final String roomName;
  final int memberCount;
  final VoidCallback onBack;

  const _TopBar({required this.roomName, required this.memberCount, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.8),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.5)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5))],
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: onBack,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.background, shape: BoxShape.circle),
                  child: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.secondary, size: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(roomName, style: AppTextStyles.headlineSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.secondary), overflow: TextOverflow.ellipsis),
                    Row(
                      children: [
                        Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text('LIVE TRIP', style: AppTextStyles.labelSmall.copyWith(color: AppColors.success, fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 1.0)),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: AppColors.secondary, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    const Icon(Icons.people_rounded, color: Colors.white, size: 12),
                    const SizedBox(width: 6),
                    Text('$memberCount', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapControlAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final Color? color;

  const _MapControlAction({required this.label, required this.icon, required this.isActive, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: isActive ? (color ?? AppColors.primary) : Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
              border: Border.all(color: Colors.white.withOpacity(0.3)),
            ),
            child: Icon(icon, color: isActive ? Colors.white : (color ?? AppColors.secondary), size: 22),
          ),
        ),
      ),
    ));
  }
}

class _StatusBadge extends StatelessWidget {
  final Color color;
  final String text;
  const _StatusBadge({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width - 140),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.radar_rounded, color: color, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
