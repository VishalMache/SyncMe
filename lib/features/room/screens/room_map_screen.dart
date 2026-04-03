import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/location_service.dart';
import '../bloc/map_bloc.dart';
import '../bloc/room_bloc.dart';
import '../../location/bloc/location_bloc.dart';
import '../../sos/bloc/sos_bloc.dart';
import '../repository/pin_repository.dart';
import '../widgets/drop_pin_sheet.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/pin_detail_sheet.dart';
import '../widgets/sos_button_widget.dart';
import '../model/room_member_model.dart';
import '../model/room_model.dart';

class RoomMapScreen extends StatefulWidget {
  final String roomId;
  final RoomModel room;
  const RoomMapScreen({super.key, required this.roomId, required this.room});

  @override
  State<RoomMapScreen> createState() => _RoomMapScreenState();
}

class _RoomMapScreenState extends State<RoomMapScreen> {
  GoogleMapController? _mapController;
  String? _mapStyle;
  late final MapBloc _mapBloc;
  late final LocationBloc _locationBloc;
  late final RoomBloc _roomBloc;
  late final PinRepository _pinRepository;

  static const _initialZoom = 15.0;
  static const _defaultLatLng = LatLng(18.5204, 73.8567); // Pune fallback

  @override
  void initState() {
    super.initState();
    _mapBloc = context.read<MapBloc>();
    _locationBloc = context.read<LocationBloc>();
    _roomBloc = context.read<RoomBloc>();
    _pinRepository = context.read<PinRepository>();

    _loadMapStyle();
    
    // ONLY request permission/start tracking if room is ACTIVE (Privacy-by-Design)
    if (widget.room.status == RoomStatus.active) {
      _startTrackingWithProfile();
    } else {
      debugPrint('ℹ️ MAP: Room is ${widget.room.status} — delaying location tracking.');
    }

    // Seed member list immediately if already loaded
    _seedMembers();

    // Start live pin subscription and seed existing pins
    _initPins();

    // Hook up marker taps to show the bottom sheet
    context.read<LocationService>().onMarkerTap = (userId) async {
      if (!mounted) return;
      final mapState = _mapBloc.state;

      final payload = Map<String, dynamic>.from(
          mapState.rawLocations[userId] as Map<String, dynamic>? ?? {});
      if (payload.isEmpty) return;

      // Always try to fetch the freshest profile from DB
      try {
        final profile = await Supabase.instance.client
            .from('users')
            .select('display_name, avatar_url, phone')
            .eq('id', userId)
            .maybeSingle();
        if (profile != null) {
          payload['display_name'] = profile['display_name'];
          payload['avatar_url'] = profile['avatar_url'];
          payload['phone'] = profile['phone'];
        }
      } catch (e) {
        debugPrint('⚠️ MAP: member profile fetch failed → $e');
      }

      if (!mounted) return;

      // Build a synthetic RoomMemberModel from fetched data so the
      // sheet's member-based logic works even if RoomBloc isn't loaded.
      RoomMemberModel? member;
      final roomState = _roomBloc.state;
      if (roomState is RoomLoaded) {
        member = roomState.members.cast<RoomMemberModel?>().firstWhere(
              (m) => m?.userId == userId,
              orElse: () => null,
            );
      }

      MemberDetailSheet.show(
        context,
        member: member,
        payload: payload,
        myLatLng: mapState.myLatLng,
      );
    };

    // Hook up pin taps to show the pin detail sheet
    context.read<LocationService>().onPinTap = (pinId) {
      if (!mounted) return;
      final mapState = _mapBloc.state;
      final pin = mapState.pins[pinId];
      if (pin == null) return;
      final roomState = _roomBloc.state;
      final roomCreatorId =
          roomState is RoomLoaded ? roomState.room.createdBy : '';
      PinDetailSheet.show(context, pin: pin, roomCreatorId: roomCreatorId);
    };
  }

  Future<void> _initPins() async {
    // Subscribe for live pin broadcasts
    _mapBloc.add(MapPinSubscriptionStarted(widget.roomId));
    // Seed existing active pins from DB
    try {
      final pins = await _pinRepository.getPins(widget.roomId);
      if (mounted) _mapBloc.add(MapPinsLoaded(pins));
    } catch (e) {
      debugPrint('⚠️ MAP: failed to load pins → $e');
    }
  }

  Future<void> _startTrackingWithProfile() async {
    String? displayName;
    String? avatarUrl;

    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid != null) {
        final profile = await client
            .from('users')
            .select('display_name, avatar_url')
            .eq('id', uid)
            .maybeSingle();
        if (profile != null) {
          displayName = profile['display_name'] as String?;
          avatarUrl = profile['avatar_url'] as String?;
        }
      }
    } catch (e) {
      debugPrint('⚠️ MAP: profile fetch failed → $e');
    }

    if (!mounted) return;

    _locationBloc.add(LocationTrackingStarted(
      widget.roomId,
      displayName: displayName,
      avatarUrl: avatarUrl,
    ));
    _locationBloc.add(LocationSubscriptionStarted(widget.roomId));
  }

  void _seedMembers() {
    final roomState = _roomBloc.state;
    if (roomState is RoomLoaded && roomState.members.isNotEmpty) {
      _mapBloc.add(MapMembersUpdated(roomState.members));
    }
  }

  @override
  void dispose() {
    _mapBloc.add(const MapSubscriptionStopped());
    _mapBloc.add(const MapPinSubscriptionStopped());
    _mapController?.dispose();
    if (mounted) {
      context.read<LocationService>().onMarkerTap = null;
      context.read<LocationService>().onPinTap = null;
    }
    super.dispose();
  }

  Future<void> _loadMapStyle() async {
    try {
      final style = await rootBundle.loadString('assets/map_style_silver.json');
      setState(() => _mapStyle = style);
    } catch (e) {
      debugPrint('⚠️ MAP: style load failed → $e');
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  Future<void> _moveToUser(LatLng target) async {
    await _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(target, _initialZoom),
    );
  }

  bool _hasAnySos(MapState mapState) {
    if (mapState.isSos) return true;
    for (final loc in mapState.rawLocations.values) {
      if ((loc as Map<String, dynamic>)['is_sos'] == true) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        // Forward camera to user location
        BlocListener<MapBloc, MapState>(
          listenWhen: (prev, curr) =>
              curr.followMyLocation &&
              curr.myLatLng != null &&
              curr.myLatLng != prev.myLatLng,
          listener: (context, state) {
            if (state.followMyLocation && state.myLatLng != null) {
              _moveToUser(state.myLatLng!);
            }
          },
        ),
        // Defer MapSubscriptionStarted until LocationTracking is active so
        // MapBloc reuses the shared _broadcastChannel (not a new orphan).
        BlocListener<LocationBloc, LocationState>(
          listenWhen: (prev, curr) =>
              prev is! LocationTracking && curr is LocationTracking,
          listener: (context, state) {
            debugPrint('✅ MAP SCREEN: LocationTracking active — starting MapSubscription');
            _mapBloc.add(MapSubscriptionStarted(widget.roomId));
          },
        ),
        // Feed updated member list into MapBloc for rich markers
        BlocListener<RoomBloc, RoomState>(
          listenWhen: (prev, curr) {
            if (curr is RoomEnded) return true;
            if (curr is! RoomLoaded) return false;
            if (prev is! RoomLoaded) return true;
            return prev.members != curr.members;
          },
          listener: (context, state) {
            if (state is RoomLoaded) {
              _mapBloc.add(MapMembersUpdated(state.members));
            } else if (state is RoomEnded) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Room has ended')),
              );
              // Stop tracking
              context.read<LocationBloc>().add(const LocationTrackingStopped());
              context.read<LocationBloc>().add(const LocationSubscriptionStopped());
              
              context.go('/room/${state.room.id}/history?roomName=${Uri.encodeComponent(state.room.name)}');
            }
          },
        ),
      ],
      child: Scaffold(
        body: BlocBuilder<MapBloc, MapState>(
          builder: (context, mapState) {
            final initialTarget = mapState.myLatLng ?? _defaultLatLng;

            return Stack(
              children: [
                // ── Full screen map ──────────────────────────────────
                GoogleMap(
                  onMapCreated: _onMapCreated,
                  style: _mapStyle,
                  initialCameraPosition: CameraPosition(
                    target: initialTarget,
                    zoom: _initialZoom,
                  ),
                  markers: {
                    ...mapState.markers.values,
                    ...mapState.pinMarkers.values,
                  },
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  compassEnabled: true,
                  mapToolbarEnabled: false,
                  zoomControlsEnabled: false,
                  buildingsEnabled: false,
                  onLongPress: (LatLng pos) => DropPinSheet.show(
                    context,
                    position: pos,
                    roomId: widget.roomId,
                  ),
                ),

                // ── SOS Overlay ──────────────────────────────────────
                if (_hasAnySos(mapState))
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        color: const Color(0xFFC0392B).withAlpha(50),
                      ),
                    ),
                  ),

                // ── Top bar ──────────────────────────────────────────
                Positioned(
                  top: MediaQuery.of(context).padding.top + 8,
                  left: 12,
                  right: 12,
                  child: _TopBar(
                    roomId: widget.roomId,
                    memberCount: mapState.rawLocations.length,
                    onBack: () {
                      _locationBloc.add(const LocationTrackingStopped());
                      _locationBloc.add(const LocationSubscriptionStopped());
                      context.pop();
                    },
                  ),
                ),

                // ── Bottom controls ──────────────────────────────────
                Positioned(
                  bottom: 32,
                  right: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Follow me toggle
                      FloatingActionButton.small(
                        heroTag: 'follow',
                        backgroundColor: mapState.followMyLocation
                            ? const Color(0xFFFF8A65)
                            : Colors.white,
                        onPressed: () =>
                            _mapBloc.add(const MapCameraFollowToggled()),
                        child: Icon(
                          Icons.my_location_rounded,
                          color: mapState.followMyLocation
                              ? Colors.white
                              : const Color(0xFF2C3E50),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Chat Button
                      FloatingActionButton.small(
                        heroTag: 'chat',
                        backgroundColor: Colors.white,
                        onPressed: () => context.push('/room/${widget.roomId}/chat'),
                        child: const Icon(
                          Icons.chat_bubble_rounded,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // SOS Button (72dp FAB widget)
                      SosButtonWidget(roomId: widget.roomId),
                      const SizedBox(height: 12),

                      // Pause button
                      FloatingActionButton.small(
                        heroTag: 'pause',
                        backgroundColor: mapState.isPaused
                            ? const Color(0xFFFF8A65)
                            : Colors.white,
                        onPressed: () => _mapBloc.add(const MapPauseToggled()),
                        child: Icon(
                          mapState.isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          color: mapState.isPaused
                              ? Colors.white
                              : const Color(0xFF2C3E50),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // End room button (creator only)
                      BlocBuilder<RoomBloc, RoomState>(
                        builder: (context, roomState) {
                          if (roomState is RoomLoaded &&
                              roomState.room.createdBy ==
                                  _currentUid()) {
                            return FloatingActionButton(
                              heroTag: 'end_room',
                              backgroundColor: const Color(0xFFC0392B),
                              onPressed: () => _confirmEnd(context),
                              child: const Icon(Icons.stop_rounded,
                                  color: Colors.white),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ],
                  ),
                ),

                // ── Member count pill ────────────────────────────────
                Positioned(
                  bottom: 32,
                  left: 16,
                  child: _MemberCountPill(
                    count: mapState.rawLocations.length,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _currentUid() =>
      context.read<LocationBloc>().state is LocationTracking
          ? (context.read<LocationBloc>().state as LocationTracking).roomId
          : '';

  Future<void> _confirmEnd(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('End Room',
            style: TextStyle(
                fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
        content: const Text(
            'End this room for everyone? This cannot be undone.',
            style: TextStyle(fontFamily: 'Poppins')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFC0392B)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End Room',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      _roomBloc.add(RoomEndRequested(widget.roomId));
      _locationBloc.add(const LocationTrackingStopped());
      context.go('/home');
    }
  }
}

// ── Top bar ───────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final String roomId;
  final int memberCount;
  final VoidCallback onBack;

  const _TopBar({
    required this.roomId,
    required this.memberCount,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2C3E50).withAlpha(220),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
            child: const Icon(Icons.arrow_back_rounded,
                color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'LIVE',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 1.5,
              ),
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF27AE60),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                const Icon(Icons.circle, color: Colors.white, size: 8),
                const SizedBox(width: 4),
                Text(
                  '$memberCount',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Member count pill ─────────────────────────────────────────────────────────

class _MemberCountPill extends StatelessWidget {
  final int count;
  const _MemberCountPill({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(30),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people_rounded,
              size: 16, color: Color(0xFF2C3E50)),
          const SizedBox(width: 6),
          Text(
            '$count online',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2C3E50),
            ),
          ),
        ],
      ),
    );
  }
}