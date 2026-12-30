// lib/features/home/screens/home_screen.dart
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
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
  GoogleMapController? _map;
  // True when the user already allowed the location. Home never asks itself.
  bool _showMe = false;

  @override
  void initState() {
    super.initState();
    _reload();
    _showMyPosition(ask: false);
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

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 5)  return 'Rest up';
    if (hour < 12) return 'Good morning';
    if (hour < 14) return 'Fuel up';
    if (hour < 17) return 'Good afternoon';
    if (hour < 20) return 'Good evening';
    return 'Night hiker';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: AppColors.surfaceVariant,
      body: MultiBlocListener(
        listeners: [
          BlocListener<RoomBloc, RoomState>(
            listener: (context, state) {
              if (state is MyRecentRoomsLoaded) {
                setState(() => _recentRooms = state.rooms);
              }
            },
          ),
          BlocListener<GroupBloc, GroupState>(
            listener: (context, state) {
              if (state is GroupLeft) {
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              } else if (state is GroupDeleted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Group deleted successfully!')),
                );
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
                // Keeps the Google logo and the user above the sheet.
                padding: EdgeInsets.only(
                    top: media.padding.top + 64, bottom: media.size.height * 0.55),
                onMapCreated: (controller) => _map = controller,
                myLocationEnabled: _showMe,
                myLocationButtonEnabled: false,
                compassEnabled: false,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
              ),
            ),
            Positioned(
              top: media.padding.top + 12, left: 20, right: 20,
              child: Row(
                children: [
                  const LakeBrand(),
                  const Spacer(),
                  _buildAvatar(context),
                ],
              ),
            ),
            Positioned(
              right: 20,
              bottom: media.size.height * 0.55 + 16,
              child: LakeRoundButton(
                icon: LucideIcons.locateFixed,
                label: 'Show my position',
                onTap: () => _showMyPosition(ask: true),
              ),
            ),
            DraggableScrollableSheet(
              initialChildSize: 0.55,
              minChildSize: 0.55,
              maxChildSize: 0.9,
              snap: true,
              builder: (context, scroll) => Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                  boxShadow: lakeShadow,
                ),
                child: ListView(
                  controller: scroll,
                  // Leaves room for the floating navigation bar.
                  padding: EdgeInsets.fromLTRB(20, 0, 20, media.padding.bottom + 104),
                  children: [
                    const LakeHandle(),
                    _buildTrip(context),
                    _buildGroups(context),
                    _buildTrips(context),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16, right: 16, bottom: media.padding.bottom + 14,
              child: _buildNav(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        String? avatarUrl;
        if (state is ProfileLoaded) avatarUrl = state.user.avatarUrl;
        if (state is ProfileUpdating) avatarUrl = state.user.avatarUrl;
        final uid = Supabase.instance.client.auth.currentUser?.id;
        return Semantics(
          button: true,
          label: 'Profile',
          child: GestureDetector(
            onTap: () => context.push('/profile'),
            child: Container(
              width: 50, height: 50,
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: lakeShadow,
              ),
              child: ClipOval(child: LakeArt.image(avatarUrl, LakeArt.avatar(uid))),
            ),
          ),
        );
      },
    );
  }

  String _firstName(ProfileState state) {
    if (state is ProfileLoaded) return state.user.displayName.split(' ').first;
    if (state is ProfileUpdating) return state.user.displayName.split(' ').first;
    return '';
  }

  // ── LIVE TRIP, OR A GREETING ──
  Widget _buildTrip(BuildContext context) {
    return BlocBuilder<TripCubit, TripState>(
      builder: (context, state) {
        final trip = state.trip;
        final live =
            _recentRooms.where((r) => r.status == RoomStatus.active).firstOrNull;
        final roomId = trip?.roomId ?? live?.id;
        if (roomId == null) {
          return BlocBuilder<ProfileBloc, ProfileState>(
            builder: (context, profile) {
              final name = _firstName(profile);
              return Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 14),
                child: Text(
                  name.isEmpty ? _getGreeting() : '${_getGreeting()}, $name',
                  style: AppTextStyles.headlineMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          );
        }
        final groups = context.watch<GroupBloc>().state;
        final groupId =
            _recentRooms.where((r) => r.id == roomId).firstOrNull?.groupId;
        final group = groups is GroupsLoaded
            ? groups.groups.where((g) => g.id == groupId).firstOrNull?.name
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trip != null ? '•  Sharing location' : '•  Live trip',
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.success),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => context.push('/room/$roomId/map'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  icon: const Icon(LucideIcons.arrowUpRight, size: 20),
                  label: const Text('Open map'),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1),
            ),
          ],
        );
      },
    );
  }

  // ── GROUPS ──
  Widget _buildGroups(BuildContext context) {
    return BlocBuilder<GroupBloc, GroupState>(
      buildWhen: (previous, current) => ModalRoute.of(context)?.isCurrent == true,
      builder: (context, state) {
        if (state is GroupLoading) {
          return const SizedBox(
            height: 120,
            child: Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
          );
        }
        final groups = state is GroupsLoaded ? state.groups : const <GroupModel>[];
        if (groups.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => context.push('/group/create'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.onSurface,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(LucideIcons.plus, size: 20),
                      label: const Text('Create Group'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(27),
                        boxShadow: lakeShadow,
                      ),
                      child: OutlinedButton.icon(
                        onPressed: () => _showJoinSheet(context),
                        icon: const Icon(LucideIcons.scanLine, size: 20),
                        label: const Text('Join'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Create your first group or join a trip with a code.',
                  style: AppTextStyles.bodyLarge
                      .copyWith(color: AppColors.onSurfaceMuted)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                    child: Text('My groups', style: AppTextStyles.headlineMedium)),
                TextButton(
                  onPressed: () => _showManageGroupsSheet(context, groups),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.onSurfaceMuted,
                    minimumSize: const Size(48, 48),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Manage'),
                ),
              ],
            ),
            SizedBox(
              height: 104,
              child: ListView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                children: [
                  for (final group in groups)
                    _Tile(
                      label: group.name,
                      image: LakeArt.image(group.avatarUrl, LakeArt.cover(group.id)),
                      onTap: () async {
                        await context.push('/group/${group.id}');
                        if (context.mounted) {
                          context.read<GroupBloc>().add(const GroupsLoadRequested());
                        }
                      },
                    ),
                  _Tile(
                    label: 'Create',
                    icon: LucideIcons.plus,
                    onTap: () => context.push('/group/create'),
                  ),
                  _Tile(
                    label: 'Join',
                    icon: LucideIcons.scanLine,
                    onTap: () => _showJoinSheet(context),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ── RECENT TRIPS ──
  Widget _buildTrips(BuildContext context) {
    return Column(
      children: [
        for (final trip in _recentRooms.take(3))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _TripRow(
              room: trip,
              onReturn: () {
                if (mounted) {
                  context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
                }
              },
            ),
          ),
      ],
    );
  }

  // ── FLOATING NAVIGATION ──
  Widget _buildNav(BuildContext context) {
    Widget item(IconData icon, String label, String route) => Expanded(
          child: Tooltip(
            message: label,
            child: InkResponse(
              onTap: () => context.push(route),
              child: SizedBox(
                height: 48,
                child: Icon(icon,
                    color: AppColors.onSurface, size: 24, semanticLabel: label),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: lakeShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.house, color: AppColors.tintText, size: 24),
                  const SizedBox(width: 8),
                  Text('Home',
                      style: AppTextStyles.labelLarge
                          .copyWith(color: AppColors.tintText)),
                ],
              ),
            ),
            item(LucideIcons.messagesSquare, 'Chats', '/chat'),
            item(LucideIcons.settings, 'Settings', '/settings'),
            item(LucideIcons.userRound, 'Profile', '/profile'),
          ],
        ),
      ),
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
          Text('Join', style: AppTextStyles.headlineMedium),
          const SizedBox(height: 16),
          for (final isGroup in [true, false]) ...[
            LakeRow(
              color: AppColors.row,
              icon: isGroup ? LucideIcons.users : LucideIcons.ticket,
              title: isGroup ? 'Join a Group' : 'Join a Trip',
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
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    showLakeSheet<void>(
      context,
      builder: (sheetContext) => Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(isGroup ? 'Join Group' : 'Join Trip',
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
              label: 'Invite Code',
              controller: controller,
              hintText: isGroup ? 'ABC123' : 'XYZ789',
              validator: isGroup
                  ? Validators.validateInviteCode
                  : Validators.validateRoomCode,
              textCapitalization: TextCapitalization.characters,
              maxLength: 6,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: LakeButtons.quiet,
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (!formKey.currentState!.validate()) return;
                      final code = controller.text.trim().toUpperCase();
                      Navigator.pop(sheetContext);
                      if (isGroup) {
                        context.read<GroupBloc>().add(GroupJoinByCodeRequested(code));
                      } else {
                        context.read<RoomBloc>().add(RoomJoinByCodeRequested(code));
                      }
                    },
                    child: const Text('Join'),
                  ),
                ),
              ],
            ),
          ],
        ),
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
          Text('Manage Groups', style: AppTextStyles.headlineMedium),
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
                  ? 'Owner · Delete Group'
                  : 'Member · Leave Group',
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
      title: 'Delete Group',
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
      title: 'Leave Group',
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

/// Square picture or icon with a name below it.
class _Tile extends StatelessWidget {
  final String label;
  final Widget? image;
  final IconData? icon;
  final VoidCallback onTap;
  const _Tile({required this.label, this.image, this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 84,
          child: Column(
            children: [
              Container(
                width: 72, height: 72,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: image ??
                    Icon(icon, color: AppColors.primary, size: 28),
              ),
              const SizedBox(height: 8),
              Text(label,
                  style: AppTextStyles.labelMedium
                      .copyWith(color: AppColors.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  final RoomModel room;
  final VoidCallback? onReturn;
  const _TripRow({required this.room, this.onReturn});

  @override
  Widget build(BuildContext context) {
    final isActive = room.status == 'active';
    final isPending = room.status == 'pending';
    return Material(
      color: AppColors.row,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () async {
          await context.push('/room/${room.id}');
          onReturn?.call();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              const Icon(LucideIcons.route, color: AppColors.primary, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text(room.name,
                    style: AppTextStyles.headlineSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Text(
                isActive ? 'Live' : isPending ? 'Not started' : 'Ended',
                style: AppTextStyles.bodySmall.copyWith(
                    color: isActive ? AppColors.success : AppColors.onSurfaceMuted),
              ),
              const SizedBox(width: 8),
              const Icon(LucideIcons.chevronRight,
                  color: AppColors.onSurfaceMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
