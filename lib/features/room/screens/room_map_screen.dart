// lib/features/room/screens/room_map_screen.dart
import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/location_service.dart';
import '../bloc/map_bloc.dart';
import '../bloc/room_bloc.dart';
import '../../location/bloc/location_bloc.dart';
import '../../sos/bloc/sos_bloc.dart';
import '../repository/pin_repository.dart';
import '../repository/room_repository.dart';
import '../widgets/drop_pin_sheet.dart';
import '../widgets/member_detail_sheet.dart';
import '../widgets/pin_detail_sheet.dart';
import '../widgets/sos_button_widget.dart';
import '../model/room_member_model.dart';
import '../model/room_model.dart';
import '../../../core/widgets/network_status_banner.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';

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

    // Subscribe to room updates for member changes - ensures we get new members in real-time
    _roomBloc.add(RoomSubscribeRequested(widget.roomId));

    if (widget.room.status == RoomStatus.active) {
      _startTrackingWithProfile();
      // Start map subscription immediately; also triggered by LocationTracking listener as fallback
      _mapBloc.add(MapSubscriptionStarted(widget.roomId));
    }

    _seedInitialLocation();
    _seedMembers();
    _initPins();

    context.read<LocationService>().onMarkerTap = (userId) async {
      if (!mounted) return;
      final mapState = _mapBloc.state;
      final payload = Map<String, dynamic>.from(mapState.rawLocations[userId] as Map<String, dynamic>? ?? {});
      if (payload.isEmpty) return;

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

      RoomMemberModel? member;
      final roomState = _roomBloc.state;
      if (roomState is RoomLoaded) {
        member = roomState.members.cast<RoomMemberModel?>().firstWhere(
              (m) => m?.userId == userId,
              orElse: () => null,
            );
      }

      MemberDetailSheet.show(context, member: member, payload: payload, myLatLng: mapState.myLatLng);
    };

    context.read<LocationService>().onPinTap = (pinId) {
      if (!mounted) return;
      final mapState = _mapBloc.state;
      final pin = mapState.pins[pinId];
      if (pin == null) return;
      final roomState = _roomBloc.state;
      final roomCreatorId = roomState is RoomLoaded ? roomState.room.createdBy : '';
      PinDetailSheet.show(context, pin: pin, roomCreatorId: roomCreatorId);
    };
  }

  Future<void> _initPins() async {
    _mapBloc.add(MapPinSubscriptionStarted(widget.roomId));
    try {
      final pins = await _pinRepository.getPins(widget.roomId);
      if (mounted) _mapBloc.add(MapPinsLoaded(pins));
    } catch (e) {
      debugPrint('⚠️ MAP: failed to load pins → $e');
    }
  }

  Future<void> _seedInitialLocation() async {
    try {
      final pos = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 3),
          );
      if (mounted) {
        _mapBloc.add(MapMyLocationInitialized(LatLng(pos.latitude, pos.longitude)));
      }
    } catch (_) {}
  }

  Future<void> _startTrackingWithProfile() async {
    String? displayName;
    String? avatarUrl;
    try {
      final client = Supabase.instance.client;
      final uid = client.auth.currentUser?.id;
      if (uid != null) {
        final profile = await client.from('users').select('display_name, avatar_url').eq('id', uid).maybeSingle();
        if (profile != null) {
          displayName = profile['display_name'] as String?;
          avatarUrl = profile['avatar_url'] as String?;
        }
      }
    } catch (e) {
      debugPrint('⚠️ MAP: profile fetch failed → $e');
    }
    if (!mounted) return;
    _locationBloc.add(LocationTrackingStarted(widget.roomId, displayName: displayName, avatarUrl: avatarUrl));
    _locationBloc.add(LocationSubscriptionStarted(widget.roomId));
  }

  void _seedMembers() {
    final roomState = _roomBloc.state;
    if (roomState is RoomLoaded && roomState.members.isNotEmpty) {
      _mapBloc.add(MapMembersUpdated(roomState.members));
    } else {
      // If no members in state, fetch them now
      _loadMembersForMap();
    }
  }

  Future<void> _loadMembersForMap() async {
    try {
      final members = await context.read<RoomRepository>().getRoomMembers(widget.roomId);
      if (mounted) {
        _mapBloc.add(MapMembersUpdated(members));
      }
    } catch (e) {
      debugPrint('⚠️ MAP: failed to load members → $e');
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
      // Apply via controller if already created, else store for onMapCreated
      if (_mapController != null) {
        await _mapController!.setMapStyle(style);
      } else {
        _mapStyle = style;
      }
    } catch (e) {
      debugPrint('⚠️ MAP: style load failed → $e');
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    // Apply style that may have loaded before controller was ready
    if (_mapStyle != null) {
      controller.setMapStyle(_mapStyle);
    }
    // Animate camera to seeded location if already available
    final myLoc = _mapBloc.state.myLatLng;
    if (myLoc != null) {
      controller.animateCamera(CameraUpdate.newLatLngZoom(myLoc, _initialZoom));
    }
  }

  Future<void> _moveToUser(LatLng target) async {
    await _mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, _initialZoom));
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
        BlocListener<MapBloc, MapState>(
          listenWhen: (prev, curr) => curr.followMyLocation && curr.myLatLng != null && curr.myLatLng != prev.myLatLng,
          listener: (context, state) {
            if (state.followMyLocation && state.myLatLng != null) {
              _moveToUser(state.myLatLng!);
            }
          },
        ),
        BlocListener<LocationBloc, LocationState>(
          listenWhen: (prev, curr) => prev is! LocationTracking && curr is LocationTracking,
          listener: (context, state) {
            _mapBloc.add(MapSubscriptionStarted(widget.roomId));
          },
        ),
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
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Room has ended')));
              context.read<LocationBloc>().add(const LocationTrackingStopped());
              context.read<LocationBloc>().add(const LocationSubscriptionStopped());
              context.go('/group/${state.room.groupId}');
            }
          },
        ),
      ],
      child: Scaffold(
        body: Stack(
          children: [
            // ── Map (stable — never rebuilt by BlocBuilder) ──
            BlocBuilder<MapBloc, MapState>(
              buildWhen: (prev, curr) => prev.markers != curr.markers || prev.pinMarkers != curr.pinMarkers,
              builder: (context, mapState) {
                return GoogleMap(
                  onMapCreated: _onMapCreated,
                  initialCameraPosition: CameraPosition(
                    target: _defaultLatLng,
                    zoom: _initialZoom,
                  ),
                  markers: {...mapState.markers.values, ...mapState.pinMarkers.values},
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  compassEnabled: false,
                  mapToolbarEnabled: false,
                  zoomControlsEnabled: false,
                  buildingsEnabled: false,
                  onLongPress: (LatLng pos) => DropPinSheet.show(context, position: pos, roomId: widget.roomId),
                );
              },
            ),

            // ── Overlays (BlocBuilder for UI state, not map) ──
            BlocBuilder<MapBloc, MapState>(
              builder: (context, mapState) {
                return Stack(
                  children: [
                    // ── SOS Overlay ──
                    if (_hasAnySos(mapState))
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.error.withOpacity(0.5), width: 10),
                            ),
                            child: Container(
                              color: AppColors.error.withOpacity(0.1),
                            ),
                          ),
                        ),
                      ),

                    // ── Network Status Banner ──
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: const NetworkStatusBanner(),
                      ),
                    ),

                    // ── Premium Top Bar ──
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 40,
                      left: 20,
                      right: 20,
                      child: _TopBar(
                        roomName: widget.room.name,
                        memberCount: mapState.liveCount,
                        onBack: () {
                          _locationBloc.add(const LocationTrackingStopped());
                          _locationBloc.add(const LocationSubscriptionStopped());
                          context.pop();
                        },
                      ),
                    ),

                    // ── Bottom Controls Hub ──
                    Positioned(
                      bottom: MediaQuery.of(context).padding.bottom + 20,
                      right: 20,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MapControlAction(
                            icon: Icons.my_location_rounded,
                            isActive: mapState.followMyLocation,
                            onTap: () => _mapBloc.add(const MapCameraFollowToggled()),
                          ),
                          const SizedBox(height: 12),
                          _MapControlAction(
                            icon: Icons.chat_bubble_rounded,
                            isActive: false,
                            onTap: () => context.push('/room/${widget.roomId}/chat'),
                          ),
                          const SizedBox(height: 12),
                          SosButtonWidget(roomId: widget.roomId),
                          const SizedBox(height: 12),
                          _MapControlAction(
                            icon: mapState.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                            isActive: mapState.isPaused,
                            onTap: () => _mapBloc.add(const MapPauseToggled()),
                          ),
                          const SizedBox(height: 12),
                          // End Room Action
                          BlocBuilder<RoomBloc, RoomState>(
                            builder: (context, roomState) {
                              if (roomState is RoomLoaded && roomState.room.createdBy == _currentUid()) {
                                return _MapControlAction(
                                  icon: Icons.stop_rounded,
                                  isActive: false,
                                  color: AppColors.error,
                                  onTap: () => _confirmEnd(context),
                                );
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                        ],
                      ),
                    ),

                    // ── Live Status Badge ──
                    Positioned(
                      bottom: MediaQuery.of(context).padding.bottom + 20,
                      left: 20,
                      child: _LiveStatusBadge(count: mapState.liveCount),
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

  String _currentUid() => Supabase.instance.client.auth.currentUser?.id ?? '';

  Future<void> _confirmEnd(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        title: Text('End Trek', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900)),
        content: Text('Finish this trek for all members? This action is permanent.', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End Trek', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      _roomBloc.add(RoomEndRequested(widget.roomId));
      _locationBloc.add(const LocationTrackingStopped());
    }
  }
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
                        Text('LIVE TREK', style: AppTextStyles.labelSmall.copyWith(color: AppColors.success, fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 1.0)),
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
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final Color? color;

  const _MapControlAction({required this.icon, required this.isActive, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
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
    );
  }
}

class _LiveStatusBadge extends StatelessWidget {
  final int count;
  const _LiveStatusBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.radar_rounded, color: AppColors.success, size: 18),
          const SizedBox(width: 8),
          Text('$count Members Synced', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
        ],
      ),
    );
  }
}