// lib/features/home/screens/home_screen.dart
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../group/bloc/group_bloc.dart';
import '../../group/model/group_model.dart';
import '../../room/bloc/room_bloc.dart';
import '../../room/model/room_model.dart';
import '../../../core/trip/trip_cubit.dart';
import '../../profile/bloc/profile_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/lake.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final GoRouterDelegate _routes;
  bool _wasHome = true;
  List<RoomModel> _recentRooms = [];
  // The last list that loaded. A failed action must not empty the screen.
  List<GroupModel> _groups = [];
  // True while a trip code is checked by the server.
  bool _joining = false;
  GoogleMapController? _map;
  // True when the user already allowed the location. Home never asks itself.
  bool _showMe = false;
  String? _mapStyle;
  // Part of the screen that the sheet covers before the user pulls it up.
  static const _rest = 0.5;

  @override
  void initState() {
    super.initState();
    _reload();
    _showMyPosition(ask: false);
    rootBundle.loadString('assets/map_style_silver.json').then((style) {
      if (mounted) setState(() => _mapStyle = style);
    });
    _routes = GoRouter.of(context).routerDelegate..addListener(_onRoute);
  }

  void _reload() {
    context.read<GroupBloc>().add(const GroupsLoadRequested());
    context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
  }

  /// Loads the lists again each time the user comes back to this screen.
  void _onRoute() {
    final matches = _routes.currentConfiguration;
    final isHome =
        matches.isNotEmpty && matches.last.matchedLocation == '/home';
    if (isHome && !_wasHome && mounted) _reload();
    _wasHome = isHome;
  }

  @override
  void dispose() {
    _routes.removeListener(_onRoute);
    _map?.dispose();
    super.dispose();
  }

  /// Moves the map to the user. Asks for the permission only after a tap.
  Future<void> _showMyPosition({required bool ask}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (ask) await Geolocator.openLocationSettings();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (ask && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        if (ask) await Geolocator.openAppSettings();
        return;
      }
      if (permission == LocationPermission.denied) return;
      if (mounted) setState(() => _showMe = true);
      final position = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 8),
            ),
          );
      await _map?.animateCamera(CameraUpdate.newLatLngZoom(
          LatLng(position.latitude, position.longitude), 15));
    } catch (e) {
      debugPrint('Home map could not show the position: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: MultiBlocListener(
        listeners: [
          BlocListener<RoomBloc, RoomState>(
            listener: (context, state) {
              if (state is MyRecentRoomsLoaded) {
                setState(() => _recentRooms = state.rooms);
              } else if (_joining &&
                  (state is RoomJoined || state is RoomError)) {
                setState(() => _joining = false);
              }
            },
          ),
          BlocListener<GroupBloc, GroupState>(
            listener: (context, state) {
              if (state is GroupsLoaded) {
                setState(() => _groups = state.groups);
              } else if (state is GroupLeft) {
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              } else if (state is GroupDeleted) {
                // The group page says it itself when it is the one on screen.
                if (ModalRoute.of(context)?.isCurrent == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Group deleted successfully')),
                  );
                }
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              }
            },
          ),
        ],
        child: Stack(
          children: [
            Positioned.fill(
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: context.read<TripCubit>().state.position ??
                      const LatLng(20, 78),
                  zoom: context.read<TripCubit>().state.position == null ? 4 : 15,
                ),
                style: _mapStyle,
                // Keeps the Google logo and the user above the sheet.
                padding: EdgeInsets.only(
                    top: media.padding.top + 64, bottom: media.size.height * _rest),
                onMapCreated: (controller) => _map = controller,
                myLocationEnabled: _showMe,
                myLocationButtonEnabled: false,
                compassEnabled: false,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
              ),
            ),
            Positioned(
              top: media.padding.top + 12, left: 16, right: 16,
              child: Row(
                children: [
                  _buildAvatar(context),
                  const Spacer(),
                  LakeRoundButton(
                    icon: LucideIcons.messageCircle,
                    label: 'Chats',
                    onTap: () => context.push('/chat'),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: media.size.height * _rest + 16,
              child: LakeRoundButton(
                icon: LucideIcons.locateFixed,
                label: 'Show my position',
                onTap: () => _showMyPosition(ask: true),
              ),
            ),
            DraggableScrollableSheet(
              initialChildSize: _rest,
              minChildSize: _rest,
              maxChildSize: 0.92,
              snap: true,
              builder: (context, scroll) => Container(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: lakeShadow,
                ),
                child: ListView(
                  controller: scroll,
                  padding: EdgeInsets.fromLTRB(20, 0, 20, media.padding.bottom + 24),
                  children: [
                    const LakeHandle(),
                    _buildTrip(context),
                    _buildGroups(context),
                    _buildTrips(context),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The user's picture opens the profile, where the settings are too.
  Widget _buildAvatar(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final user = switch (state) {
          ProfileLoaded(:final user) => user,
          ProfileUpdating(:final user) => user,
          ProfileUpdateSuccess(:final user) => user,
          ProfileError(:final user) => user,
          _ => null,
        };
        return Semantics(
          button: true,
          label: 'Profile and settings',
          child: Container(
            decoration: const BoxDecoration(
                shape: BoxShape.circle, boxShadow: lakeShadow),
            child: Stack(
              children: [
                LakeAvatar(
                  url: user?.avatarUrl,
                  id: Supabase.instance.client.auth.currentUser?.id,
                  name: user?.displayName,
                  size: 48,
                  ring: Colors.white,
                ),
                // Above the picture, so the ripple shows on it.
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(onTap: () => context.push('/profile')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── LIVE TRIP, OR THE START ──
  Widget _buildTrip(BuildContext context) {
    return BlocBuilder<TripCubit, TripState>(
      builder: (context, state) {
        final trip = state.trip;
        final live =
            _recentRooms.where((r) => r.status == RoomStatus.active).firstOrNull;
        final roomId = trip?.roomId ?? live?.id;
        if (roomId == null) {
          return Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Where is everyone?',
                    style: AppTextStyles.displayLarge),
                const SizedBox(height: 6),
                Text('Start a trip in a group to see each other on one map.',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.onSurfaceMuted)),
              ],
            ),
          );
        }
        final groupId =
            _recentRooms.where((r) => r.id == roomId).firstOrNull?.groupId;
        final group = _groups.where((g) => g.id == groupId).firstOrNull?.name;
        return Container(
          margin: const EdgeInsets.only(bottom: 24),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.row,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8, height: 8,
                    decoration: const BoxDecoration(
                        color: AppColors.success, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    trip != null ? 'Sharing your location' : 'Live trip',
                    style: AppTextStyles.labelMedium
                        .copyWith(color: AppColors.success),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                trip?.roomName ?? live!.name,
                style: AppTextStyles.displayLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (group != null)
                Text(
                  group,
                  style: AppTextStyles.bodyLarge
                      .copyWith(color: AppColors.onSurfaceMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () => context.push('/room/$roomId/map'),
                iconAlignment: IconAlignment.end,
                icon: const Icon(LucideIcons.arrowRight, size: 20),
                label: const Text('Open map'),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── GROUPS ──
  Widget _buildGroups(BuildContext context) {
    return BlocBuilder<GroupBloc, GroupState>(
      buildWhen: (previous, current) => ModalRoute.of(context)?.isCurrent == true,
      builder: (context, state) {
        // The spinner only when there is no list to keep on screen.
        if (state is GroupLoading && _groups.isEmpty) {
          return const SizedBox(
            height: 120,
            child: Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
          );
        }
        final groups = state is GroupsLoaded ? state.groups : _groups;
        // With no group yet, "New group" is the one thing to do.
        final actions = Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => context.push('/group/create'),
                style: groups.isEmpty ? null : LakeButtons.dark,
                icon: const Icon(LucideIcons.plus, size: 20),
                label: const Text('New group'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: _joining ? null : () => _showJoinSheet(context),
                style: LakeButtons.quiet,
                child: _joining
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: AppColors.onSurface))
                    : const Text('Join with code'),
              ),
            ),
          ],
        );
        if (groups.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              actions,
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                        'Got a code from a friend? Tap Join with code.',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.onSurfaceMuted)),
                  ),
                  IconButton(
                  tooltip: 'Refresh',
                  onPressed: _reload,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(LucideIcons.refreshCw,
                      size: 18, color: AppColors.onSurfaceMuted),
                ),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                    child: Text('Groups', style: AppTextStyles.headlineMedium)),
                TextButton(
                  onPressed: () => _showManageGroupsSheet(context, groups),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.onSurfaceMuted,
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Manage'),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _reload,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(LucideIcons.refreshCw,
                      size: 18, color: AppColors.onSurfaceMuted),
                ),
              ],
            ),
            for (final group in groups)
              _Line(
                leading: SizedBox.square(
                  dimension: 44,
                  child: LakeCover(
                      url: group.avatarUrl,
                      id: group.id,
                      name: group.name,
                      radius: 14),
                ),
                title: group.name,
                onTap: () async {
                  await context.push('/group/${group.id}');
                  if (context.mounted) {
                    context.read<GroupBloc>().add(const GroupsLoadRequested());
                  }
                },
              ),
            const SizedBox(height: 16),
            actions,
          ],
        );
      },
    );
  }

  // ── RECENT TRIPS ──
  Widget _buildTrips(BuildContext context) {
    if (_recentRooms.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        const Text('Recent trips', style: AppTextStyles.headlineMedium),
        const SizedBox(height: 4),
        for (final trip in _recentRooms.take(3))
          _Line(
            leading: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Container(
                  width: 12, height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: trip.status == RoomStatus.active
                        ? AppColors.success
                        : Colors.transparent,
                    border: Border.all(
                        width: 2,
                        color: trip.status == RoomStatus.active
                            ? AppColors.success
                            : AppColors.onSurfaceMuted),
                  ),
                ),
              ),
            ),
            title: trip.name,
            meta: trip.status == RoomStatus.active
                ? 'Live'
                : trip.status == RoomStatus.pending
                    ? 'Not started'
                    : 'Ended',
            metaColor: trip.status == RoomStatus.active
                ? AppColors.success
                : AppColors.onSurfaceMuted,
            onTap: () async {
              await context.push('/room/${trip.id}');
              if (context.mounted) {
                context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
              }
            },
          ),
      ],
    );
  }

  // ── JOIN SHEET ──
  void _showJoinSheet(BuildContext context) {
    showLakeSheet<void>(
      context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Join with code', style: AppTextStyles.headlineMedium),
          const SizedBox(height: 16),
          for (final isGroup in [true, false]) ...[
            LakeRow(
              color: AppColors.row,
              icon: isGroup ? LucideIcons.users : LucideIcons.ticket,
              title: isGroup ? 'Join a group' : 'Join a trip',
              subtitle:
                  isGroup ? 'Enter a group invite code' : 'Enter a trip code',
              trailing: const Icon(LucideIcons.chevronRight,
                  color: AppColors.onSurfaceMuted, size: 20),
              onTap: () {
                Navigator.pop(sheetContext);
                _showCodeInputDialog(context, isGroup: isGroup);
              },
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  void _showCodeInputDialog(BuildContext context, {required bool isGroup}) {
    showLakeSheet<void>(
      context,
      builder: (_) => _JoinCodeForm(
        isGroup: isGroup,
        onJoin: (code) {
          if (!mounted) return;
          if (isGroup) {
            context.read<GroupBloc>().add(GroupJoinByCodeRequested(code));
          } else {
            setState(() => _joining = true);
            context.read<RoomBloc>().add(RoomJoinByCodeRequested(code));
          }
        },
      ),
    );
  }

  // ── MANAGE GROUPS SHEET ──
  void _showManageGroupsSheet(BuildContext context, List<GroupModel> groups) {
    final currentUid = Supabase.instance.client.auth.currentUser?.id;
    showLakeSheet<void>(
      context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Manage groups', style: AppTextStyles.headlineMedium),
          const SizedBox(height: 16),
          if (groups.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('No groups found.',
                  style: AppTextStyles.bodyLarge
                      .copyWith(color: AppColors.onSurfaceMuted)),
            ),
          // Owners can delete a group, members can leave it.
          for (final group in groups) ...[
            LakeRow(
              color: AppColors.row,
              icon: group.ownerId == currentUid
                  ? LucideIcons.trash2
                  : LucideIcons.logOut,
              iconColor: group.ownerId == currentUid
                  ? AppColors.error
                  : AppColors.primary,
              title: group.name,
              subtitle: group.ownerId == currentUid
                  ? 'You own it · Delete group'
                  : 'Leave group',
              trailing: const Icon(LucideIcons.chevronRight,
                  color: AppColors.onSurfaceMuted, size: 20),
              onTap: () {
                Navigator.pop(sheetContext);
                if (group.ownerId == currentUid) {
                  _confirmDeleteGroup(context, group);
                } else {
                  _confirmLeaveGroup(context, group);
                }
              },
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDeleteGroup(BuildContext context, GroupModel group) async {
    final yes = await lakeConfirm(
      context,
      title: 'Delete group',
      text: 'Are you sure you want to delete "${group.name}"? This action cannot be undone.',
      yes: 'Delete',
      danger: true,
    );
    if (!yes || !context.mounted) return;
    context.read<GroupBloc>().add(GroupDeleteRequested(group.id));
  }

  Future<void> _confirmLeaveGroup(BuildContext context, GroupModel group) async {
    final yes = await lakeConfirm(
      context,
      title: 'Leave group',
      text: 'Are you sure you want to leave "${group.name}"?',
      yes: 'Leave',
    );
    if (!yes || !context.mounted) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid != null) {
      context.read<GroupBloc>().add(GroupMemberRemoveRequested(groupId: group.id, userId: uid));
    }
  }
}

/// Plain list row with a line under it: picture, name, and a short state.
class _Line extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? meta;
  final Color metaColor;
  final VoidCallback onTap;
  const _Line({
    required this.leading,
    required this.title,
    this.meta,
    this.metaColor = AppColors.onSurfaceMuted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Text(title,
                  style: AppTextStyles.headlineSmall.copyWith(fontSize: 16),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            if (meta != null) ...[
              const SizedBox(width: 8),
              Text(meta!,
                  style: AppTextStyles.bodySmall.copyWith(color: metaColor)),
            ],
            const SizedBox(width: 4),
            const Icon(LucideIcons.chevronRight,
                color: AppColors.onSurfaceMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

/// The code field of the join sheet. It owns its text controller.
class _JoinCodeForm extends StatefulWidget {
  final bool isGroup;
  final ValueChanged<String> onJoin;
  const _JoinCodeForm({required this.isGroup, required this.onJoin});

  @override
  State<_JoinCodeForm> createState() => _JoinCodeFormState();
}

class _JoinCodeFormState extends State<_JoinCodeForm> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final code = _controller.text.trim().toUpperCase();
    Navigator.pop(context);
    widget.onJoin(code);
  }

  @override
  Widget build(BuildContext context) {
    final isGroup = widget.isGroup;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(isGroup ? 'Join a group' : 'Join a trip',
              style: AppTextStyles.headlineMedium),
          const SizedBox(height: 8),
          Text(
            isGroup
                ? 'Enter the 6-character group invite code.'
                : 'Enter the 6-character trip code.',
            style: AppTextStyles.bodyLarge
                .copyWith(color: AppColors.onSurfaceMuted),
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Code',
            controller: _controller,
            hintText: isGroup ? 'ABC123' : 'XYZ789',
            validator: isGroup
                ? Validators.validateInviteCode
                : Validators.validateRoomCode,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: LakeButtons.quiet,
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _submit,
                  child: const Text('Join'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
