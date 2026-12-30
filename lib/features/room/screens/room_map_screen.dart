import 'dart:async';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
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
import '../../../core/widgets/lake.dart';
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
  late final MapBloc _map = context.read<MapBloc>();
  late final RoomBloc _rooms = context.read<RoomBloc>();
  late final TripCubit _trip = context.read<TripCubit>();
  bool _opened = false;
  // Middle of the map: the Pin button drops a pin here.
  LatLng _center = const LatLng(20, 78);

  String get _me => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _map
      ..onMemberTap = _showMember
      ..onPinTap = _showPin;
    _rooms.add(RoomLoadRequested(widget.roomId));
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
          _ => const Scaffold(
              body: Center(
                  child: CircularProgressIndicator(color: AppColors.primary))),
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
                onMapCreated: (controller) {
                  _controller = controller;
                  final me = _map.state.myLatLng;
                  if (me != null) _moveTo(me);
                },
                initialCameraPosition: CameraPosition(
                  target: _center = _map.state.myLatLng ??
                      state.markers.values.firstOrNull?.position ??
                      const LatLng(20, 78),
                  zoom: _map.state.myLatLng == null ? 4 : _zoom,
                ),
                // Keeps the Google logo and the markers clear of the panels.
                padding: EdgeInsets.only(
                    top: padding.top + 72,
                    bottom: padding.bottom + (sharing ? 236 : 176)),
                onCameraMove: (camera) => _center = camera.target,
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
          Positioned(
            top: padding.top + 8,
            left: 16,
            right: 16,
            child: Column(
              children: [
                const NetworkStatusBanner(),
                const SizedBox(height: 4),
                BlocSelector<MapBloc, MapState, int>(
                  selector: (state) => state.liveCount,
                  builder: (context, count) => _TopBar(
                    roomName: room.name,
                    memberCount: count,
                    onBack: () => context.canPop()
                        ? context.pop()
                        : context.go('/home'),
                    onEnd: room.createdBy == _me ? () => _confirmEnd(room) : null,
                  ),
                ),
                const SizedBox(height: 10),
                _buildAlerts(room),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _Panel(
              sharing: sharing,
              sos: SosButtonWidget(room: room),
              onFollow: () => _map.add(const MapCameraFollowToggled()),
              onPin: () => DropPinSheet.show(context,
                  position: _center, roomId: room.id),
              onChat: () => context.push('/room/${room.id}/chat'),
              onStart: () => startSharing(context, room),
              onStop: () => _stopSharing(room),
              onPause: (paused) => _trip.setPaused(paused),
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
    final confirmed = await lakeConfirm(
      context,
      title: 'End trip',
      text: 'End this trip for all members? Nobody can restart it.',
      yes: 'End trip',
      danger: true,
    );
    if (confirmed) _rooms.add(RoomEndRequested(room.id));
  }
}

class _Message extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;
  const _Message(
      {required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) => LakePage(
        body: LakeState(
          icon: LucideIcons.map,
          title: text,
          action: action,
          onAction: onTap,
        ),
      );
}

/// Red line that says who needs help. The user's own SOS also offers a call.
class _Alert extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final VoidCallback? onCall;
  const _Alert({required this.text, this.onTap, this.onCall});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: lakeShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: AppColors.error,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style:
                        AppTextStyles.labelLarge.copyWith(color: Colors.white),
                  ),
                ),
              ),
            ),
            if (onCall != null) ...[
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: LakeButtons.quiet,
                onPressed: onCall,
                icon: const Icon(LucideIcons.phone, size: 20),
                label: const Text('Call $emergencyNumber'),
              ),
            ],
          ],
        ),
      );
}

/// Round back button and white pills: trip name, people live, and End.
class _TopBar extends StatelessWidget {
  final String roomName;
  final int memberCount;
  final VoidCallback onBack;
  final VoidCallback? onEnd;

  const _TopBar({
    required this.roomName,
    required this.memberCount,
    required this.onBack,
    this.onEnd,
  });

  Widget _pill(Widget child, {VoidCallback? onTap}) => Container(
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: lakeShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(widthFactor: 1, child: child),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        LakeRoundButton(
            icon: LucideIcons.arrowLeft, label: 'Back', onTap: onBack),
        const SizedBox(width: 8),
        // The name gets all the room that the other pills leave.
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: _pill(Text(roomName,
                    style: AppTextStyles.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis)),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: 'Live trip, $memberCount people share their location',
                excludeSemantics: true,
                child: _pill(Text('LIVE · $memberCount',
                    style: AppTextStyles.labelLarge)),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        if (onEnd != null)
          Tooltip(
            message: 'End trip for everyone',
            child: _pill(
              Text('End',
                  style:
                      AppTextStyles.labelLarge.copyWith(color: AppColors.error)),
              onTap: onEnd,
            ),
          ),
      ],
    );
  }
}

/// White panel at the bottom: map actions, SOS, and the sharing switch.
class _Panel extends StatelessWidget {
  final bool sharing;
  final Widget sos;
  final VoidCallback onFollow;
  final VoidCallback onPin;
  final VoidCallback onChat;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final ValueChanged<bool> onPause;
  const _Panel({
    required this.sharing,
    required this.sos,
    required this.onFollow,
    required this.onPin,
    required this.onChat,
    required this.onStart,
    required this.onStop,
    required this.onPause,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: lakeShadow,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                BlocSelector<MapBloc, MapState, bool>(
                  selector: (state) => state.followMyLocation,
                  builder: (context, following) => _Action(
                    icon: LucideIcons.locateFixed,
                    label: 'Follow',
                    hint: 'Follow my position',
                    active: following,
                    onTap: onFollow,
                  ),
                ),
                _Action(
                    icon: LucideIcons.mapPin,
                    label: 'Pin',
                    hint: 'Drop a pin',
                    onTap: onPin),
                _Action(
                    icon: LucideIcons.messageCircle,
                    label: 'Chat',
                    hint: 'Chat',
                    onTap: onChat),
                const Spacer(),
                sos,
              ],
            ),
            const SizedBox(height: 8),
            if (!sharing)
              ElevatedButton.icon(
                onPressed: onStart,
                icon: const Icon(LucideIcons.navigation, size: 20),
                label: const Text('Share my location'),
              )
            else
              BlocBuilder<TripCubit, TripState>(
                builder: (context, state) {
                  final paused = state.trip?.paused ?? false;
                  // Says the truth when positions do not reach the group.
                  final problem = switch (state) {
                    TripState(link: Link.signedOut) => 'Please sign in again',
                    TripState(link: Link.offline, :final waiting) =>
                      'No connection, $waiting points saved',
                    _ => null,
                  };
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (problem != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF0C2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(problem, style: AppTextStyles.bodyLarge),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              paused
                                  ? 'Paused'
                                  : problem == null
                                      ? 'Your group sees you'
                                      : 'Saved on this phone',
                              style: AppTextStyles.headlineMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () => onPause(!paused),
                            style: TextButton.styleFrom(
                                minimumSize: const Size(64, 48)),
                            child: Text(paused ? 'Resume' : 'Pause'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ElevatedButton.icon(
                        style: LakeButtons.quiet,
                        onPressed: onStop,
                        icon: const Icon(LucideIcons.circleStop, size: 20),
                        label: const Text('Stop sharing'),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Icon with a word below it.
class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final String hint;
  final bool active;
  final VoidCallback onTap;
  const _Action({
    required this.icon,
    required this.label,
    required this.hint,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.tintText : AppColors.onSurface;
    return Semantics(
      button: true,
      label: hint,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 68, minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(label,
                  style: AppTextStyles.labelLarge.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
