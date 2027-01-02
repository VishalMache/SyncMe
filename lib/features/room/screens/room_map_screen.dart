import 'dart:async';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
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
import '../../../core/utils/route_utils.dart' show boundsOf;
import '../../../core/widgets/lake.dart';
import '../../../core/widgets/network_status_banner.dart';
import '../../sos/bloc/sos_bloc.dart';
import '../bloc/map_bloc.dart';
import '../bloc/room_bloc.dart';
import '../model/pin_state.dart';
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
  String? _mapStyle;
  // Middle of the map once it moved: the Pin button drops a pin here.
  LatLng? _center;
  // True from the tap on End until the server answers.
  bool _ending = false;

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
    if (state is RoomError) {
      if (_ending) setState(() => _ending = false);
      // Before the map is open, the error fills the page itself.
      if (_opened) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.message)));
      }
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
        _map.add(
          MapMyLocationInitialized(LatLng(last.latitude, last.longitude)),
        );
      }
    } catch (_) {
      // Without permission the map shows the other members.
    }
  }

  void _openHistory(RoomModel room) => context.openFromHome(
    '/room/${room.id}/history?roomName=${Uri.encodeComponent(room.name)}',
  );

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
    PinDetailSheet.show(
      context,
      pin: pin,
      roomCreatorId: state is RoomLoaded ? state.room.createdBy : '',
    );
  }

  /// Where the map opens, and where a pin goes before the map has moved.
  LatLng _start() =>
      _map.state.myLatLng ??
      _map.state.markers.values.firstOrNull?.position ??
      const LatLng(20, 78);

  void _moveTo(LatLng target, [double zoom = _zoom]) =>
      _controller?.animateCamera(CameraUpdate.newLatLngZoom(target, zoom));

  /// Like moving the map by hand: the next own position must not undo it.
  void _stopFollowing() {
    if (_map.state.followMyLocation) _map.add(const MapCameraFollowToggled());
  }

  void _seeEveryone() {
    final bounds = boundsOf(_map.state.fitPoints);
    if (bounds == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Nobody is sharing yet')));
      return;
    }
    _stopFollowing();
    // One place, or everybody at the same spot, has no box to fit.
    if (bounds.southwest == bounds.northeast) {
      _moveTo(bounds.southwest);
    } else {
      _controller?.animateCamera(CameraUpdate.newLatLngBounds(bounds, 56));
    }
  }

  void _goToMember(LatLng position) {
    _stopFollowing();
    _moveTo(position, 16);
  }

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
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          ),
        },
      ),
    );
  }

  Widget _buildMap(BuildContext context, RoomModel room) {
    final padding = MediaQuery.of(context).padding;
    final sharing = context.select(
      (TripCubit trip) => trip.state.isSharing(room.id),
    );
    return Scaffold(
      body: Stack(
        children: [
          BlocBuilder<MapBloc, MapState>(
            buildWhen: (a, b) =>
                a.markers != b.markers ||
                a.pinMarkers != b.pinMarkers ||
                _others(a).isEmpty != _others(b).isEmpty,
            builder: (context, state) => Listener(
              // Moving the map by hand must not be undone by the next position.
              onPointerMove: (_) => _stopFollowing(),
              child: GoogleMap(
                onMapCreated: (controller) {
                  _controller = controller;
                  final me = _map.state.myLatLng;
                  if (me != null) _moveTo(me);
                },
                initialCameraPosition: CameraPosition(
                  target:
                      _map.state.myLatLng ??
                      state.markers.values.firstOrNull?.position ??
                      const LatLng(20, 78),
                  zoom: _map.state.myLatLng == null ? 4 : _zoom,
                ),
                // Keeps the Google logo and the markers clear of the panels.
                padding: EdgeInsets.only(
                  top: padding.top + 72,
                  bottom:
                      padding.bottom +
                      (sharing ? 150 : 100) +
                      (_others(state).isEmpty ? 0 : _PeopleStrip.height),
                ),
                style: _mapStyle,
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
                    onBack: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                    onEnd: room.createdBy == _me
                        ? () => _confirmEnd(room)
                        : null,
                    ending: _ending,
                  ),
                ),
                const SizedBox(height: 10),
                // Many alerts scroll, so they never reach the buttons below.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.3,
                  ),
                  child: SingleChildScrollView(child: _buildAlerts(room)),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: _buildPeople()),
                    // Map tools sit at the right edge, in reach of the thumb.
                    Padding(
                      padding: const EdgeInsets.only(right: 16, bottom: 12),
                      child: Column(
                        children: [
                          LakeRoundButton(
                            icon: LucideIcons.messageCircle,
                            label: 'Chat',
                            onTap: () => context.push('/room/${room.id}/chat'),
                          ),
                          const SizedBox(height: 10),
                          LakeRoundButton(
                            icon: LucideIcons.mapPinPlus,
                            label: 'Drop a pin',
                            onTap: () => DropPinSheet.show(
                              context,
                              position: _center ?? _start(),
                              roomId: room.id,
                            ),
                          ),
                          const SizedBox(height: 10),
                          LakeRoundButton(
                            icon: LucideIcons.users,
                            label: 'See everyone',
                            onTap: _seeEveryone,
                          ),
                          const SizedBox(height: 10),
                          BlocSelector<MapBloc, MapState, bool>(
                            selector: (state) => state.followMyLocation,
                            builder: (context, following) => LakeRoundButton(
                              icon: LucideIcons.locateFixed,
                              label: 'Follow my position',
                              active: following,
                              onTap: () =>
                                  _map.add(const MapCameraFollowToggled()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _Panel(
                  sharing: sharing,
                  sos: SosButtonWidget(room: room, size: 56),
                  onStart: () => startSharing(context, room),
                  onStop: () => _stopSharing(room),
                  onPause: (paused) => _trip.setPaused(paused),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Positions of the other members, by user id.
  Map<String, LatLng> _others(MapState state) =>
      {...state.positions}..remove(_me);

  /// The other members who share a position. A tap shows where one is.
  Widget _buildPeople() {
    final members = switch (_rooms.state) {
      RoomLoaded(:final members) => members,
      _ => const <RoomMemberModel>[],
    };
    return BlocBuilder<MapBloc, MapState>(
      // Markers change on every clock tick, which is when somebody goes stale.
      buildWhen: (a, b) =>
          a.rawLocations != b.rawLocations || a.markers != b.markers,
      builder: (context, map) {
        final others = _others(map);
        if (others.isEmpty) return const SizedBox.shrink();
        return _PeopleStrip(
          people: [
            for (final e in others.entries)
              _Person.from(
                id: e.key,
                position: e.value,
                payload: map.rawLocations[e.key] as Map<String, dynamic>,
                member: members.where((m) => m.userId == e.key).firstOrNull,
              ),
          ],
          onTap: _goToMember,
        );
      },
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
                text:
                    '${_nameOf(members.where((m) => m.userId == id).firstOrNull)}'
                    ' needs help. Tap to see where.',
                onTap: () {
                  _stopFollowing();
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
    _ =>
      'Your SOS is active. ${sos.notified} '
          '${sos.notified == 1 ? 'person was' : 'people were'} notified.',
  };

  Future<void> _stopSharing(RoomModel room) async {
    final sos = context.read<SosBloc>().state;
    if (sos.isRaised && sos.roomId == room.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your SOS is active. Cancel it before you stop sharing.',
          ),
        ),
      );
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
    if (!confirmed || !mounted || _rooms.isClosed) return;
    setState(() => _ending = true);
    _rooms.add(RoomEndRequested(room.id));
  }
}

class _Message extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;
  const _Message({
    required this.text,
    required this.action,
    required this.onTap,
  });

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
    decoration: BoxDecoration(
      color: AppColors.error,
      borderRadius: BorderRadius.circular(16),
      boxShadow: lakeShadow,
    ),
    clipBehavior: Clip.antiAlias,
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                children: [
                  const Icon(LucideIcons.siren, color: Colors.white, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (onTap != null)
                    const Icon(
                      LucideIcons.chevronRight,
                      color: Colors.white,
                      size: 20,
                    ),
                ],
              ),
            ),
          ),
          if (onCall != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.onSurface,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: onCall,
                icon: const Icon(LucideIcons.phone, size: 20),
                label: const Text('Call $emergencyNumber'),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Person {
  final String id;
  final String name;
  final String? avatarUrl;
  final LatLng position;
  final bool sos;
  final bool stale;
  const _Person(
    this.id,
    this.name,
    this.avatarUrl,
    this.position,
    this.sos,
    this.stale,
  );

  factory _Person.from({
    required String id,
    required LatLng position,
    required Map<String, dynamic> payload,
    RoomMemberModel? member,
  }) {
    final known = member?.displayName?.trim() ?? '';
    final sent = payload['display_name']?.toString().trim() ?? '';
    return _Person(
      id,
      known.isNotEmpty
          ? known
          : sent.isNotEmpty
          ? sent
          : 'Member',
      member?.avatarUrl ?? payload['avatar_url']?.toString(),
      position,
      payload['is_sos'] == true,
      PinStateX.isStale(payload),
    );
  }
}

/// Row of faces above the panel: one per member who shares a position.
class _PeopleStrip extends StatelessWidget {
  static const height = 84.0;
  final List<_Person> people;
  final ValueChanged<LatLng> onTap;
  const _PeopleStrip({required this.people, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: SizedBox(
    height: height,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 12),
      itemCount: people.length,
      itemBuilder: (context, i) => _face(people[i]),
    ),
    ),
  );

  Widget _face(_Person p) {
    final first = p.name.split(RegExp(r'\s+')).first;
    return Semantics(
      button: true,
      label: p.sos
          ? 'Show ${p.name} on the map, needs help'
          : 'Show ${p.name} on the map',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onTap(p.position),
        child: SizedBox(
          width: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: lakeShadow,
                ),
                child: Opacity(
                  opacity: p.stale && !p.sos ? 0.55 : 1,
                  child: LakeAvatar(
                    url: p.avatarUrl,
                    id: p.id,
                    name: p.name,
                    size: 46,
                    ring: p.sos ? AppColors.error : Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: p.sos ? AppColors.error : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    color: p.sos ? Colors.white : AppColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Back button, one white chip with the trip name and who is live, and End.
class _TopBar extends StatelessWidget {
  final String roomName;
  final int memberCount;
  final VoidCallback onBack;
  final VoidCallback? onEnd;
  final bool ending;

  const _TopBar({
    required this.roomName,
    required this.memberCount,
    required this.onBack,
    this.onEnd,
    this.ending = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        LakeRoundButton(
          icon: LucideIcons.arrowLeft,
          label: 'Back',
          onTap: onBack,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: lakeShadow,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    roomName,
                    style: AppTextStyles.labelLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  label: '$memberCount people share their location',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: memberCount > 0
                              ? AppColors.success
                              : AppColors.border,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('$memberCount live', style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (onEnd != null) ...[
          const SizedBox(width: 8),
          Tooltip(
            message: 'End trip for everyone',
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: lakeShadow,
              ),
              // Material, so the ripple is drawn on the white and not under it.
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: ending ? null : onEnd,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ending
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: AppColors.error,
                            ),
                          )
                        : Text(
                            'End',
                            style: AppTextStyles.labelLarge.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// White panel at the bottom: the sharing switch with its state, and SOS.
class _Panel extends StatelessWidget {
  final bool sharing;
  final Widget sos;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final ValueChanged<bool> onPause;
  const _Panel({
    required this.sharing,
    required this.sos,
    required this.onStart,
    required this.onStop,
    required this.onPause,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: lakeShadow,
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: BlocBuilder<TripCubit, TripState>(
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
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (sharing) ...[
                  if (problem != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.notice,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(problem, style: AppTextStyles.bodyMedium),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: paused || problem != null
                                ? AppColors.border
                                : AppColors.success,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            paused
                                ? 'Paused'
                                : problem == null
                                ? 'Your group sees you'
                                : 'Saved on this phone',
                            style: AppTextStyles.headlineSmall,
                          ),
                        ),
                        TextButton(
                          onPressed: () => onPause(!paused),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(64, 48),
                          ),
                          child: Text(paused ? 'Resume' : 'Pause'),
                        ),
                      ],
                    ),
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: sharing
                          ? ElevatedButton(
                              style: LakeButtons.quiet,
                              onPressed: onStop,
                              child: const Text('Stop sharing'),
                            )
                          // Black, so that the red SOS is the only warm colour.
                          : ElevatedButton.icon(
                              style: LakeButtons.dark,
                              onPressed: onStart,
                              icon: const Icon(
                                LucideIcons.navigation,
                                size: 20,
                              ),
                              label: const Text('Share my location'),
                            ),
                    ),
                    const SizedBox(width: 10),
                    sos,
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
