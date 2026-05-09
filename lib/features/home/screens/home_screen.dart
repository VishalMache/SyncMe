// lib/features/home/screens/home_screen.dart
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../group/bloc/group_bloc.dart';
import '../../group/model/group_model.dart';
import '../../room/bloc/room_bloc.dart';
import '../../room/model/room_model.dart';
import '../../profile/bloc/profile_bloc.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_inputs.dart';
import '../../../core/widgets/app_buttons.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late AnimationController _topoController;
  late AnimationController _headerParallaxController;
  late AnimationController _bellController;
  int _currentIndex = 0;
  int _quoteIndex = 0;
  bool _hasAlert = true;

  static const _quotes = [
    '"Your group is summiting in 2 hours."',
    '💧 Tip: Check hydration every 30 mins.',
    '🧭 Tip: Always share your route plan.',
    '🌄 "Mountains are calling — go!"',
    '⚡ Tip: Rest 10 min every hour on ascent.',
  ];

  static const _altTemp = '⛰️ 1,240m  •  🌤️ 18°C';

  String _getSunInfo() {
    final now = DateTime.now();
    // Approximate sunset at 18:30 local time
    final sunset = DateTime(now.year, now.month, now.day, 18, 30);
    final diff = sunset.difference(now);
    if (diff.isNegative) {
      final sunrise = DateTime(now.year, now.month, now.day + 1, 6, 10);
      final d2 = sunrise.difference(now);
      final h = d2.inHours;
      final m = d2.inMinutes % 60;
      return '🌅 Sunrise in ${h}h ${m}m';
    }
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return '🌇 Sunset in ${h}h ${m}m';
  }

  @override
  void initState() {
    super.initState();
    _topoController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _headerParallaxController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 25),
    )..repeat();
    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    context.read<GroupBloc>().add(const GroupsLoadRequested());
  }

  @override
  void dispose() {
    _topoController.dispose();
    _headerParallaxController.dispose();
    _bellController.dispose();
    super.dispose();
  }

  void _onBottomNavTapped(int index) async {
    if (index == _currentIndex) return;
    if (index == 1) {
      context.push('/home'); // Map placeholder
    } else if (index == 2) {
      context.push('/settings'); // Chat placeholder
    } else if (index == 3) {
      await context.push('/profile');
      if (mounted) context.read<GroupBloc>().add(const GroupsLoadRequested());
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
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F3),
      bottomNavigationBar: _buildBottomNav(),
      body: MultiBlocListener(
        listeners: [
          BlocListener<RoomBloc, RoomState>(
            listener: (context, state) {
              if (state is RoomJoined) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Joined room successfully!')),
                );
                context.push('/room/${state.room.id}/lobby').then((_) {
                  if (context.mounted) context.read<GroupBloc>().add(const GroupsLoadRequested());
                });
              } else if (state is RoomError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(state.message), backgroundColor: AppColors.error),
                );
              } else if (state is RoomInitial || state is RoomEnded) {
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              }
            },
          ),
          BlocListener<GroupBloc, GroupState>(
            listener: (context, state) {
              if (state is GroupJoined) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Joined group successfully!')),
                );
                context.read<GroupBloc>().add(const GroupsLoadRequested());
                context.push('/group/${state.group.id}');
              } else if (state is GroupError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(state.message), backgroundColor: AppColors.error),
                );
              }
            },
          ),
        ],
        child: Stack(
          children: [
            // ── Background colors to fix overscroll white gap ──
            Positioned(
              top: 0, left: 0, right: 0, height: MediaQuery.of(context).size.height * 0.5,
              child: Container(color: const Color(0xFFFF7A45)), // Matches the top of the gradient
            ),
            Positioned(
              bottom: 0, left: 0, right: 0, height: MediaQuery.of(context).size.height * 0.5,
              child: Container(color: const Color(0xFFF5F5F3)), // Matches the Scaffold background
            ),
            
            // ── Main scrollable content ──
            SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: AppColors.primary,
                backgroundColor: Colors.white,
                onRefresh: () async {
                  context.read<GroupBloc>().add(const GroupsLoadRequested());
                  context.read<ProfileBloc>().add(const ProfileLoadRequested());
                  // Add a short artificial delay to make the loader feel natural
                  await Future.delayed(const Duration(milliseconds: 1200));
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  child: Container(
                    color: const Color(0xFFF5F5F3), // Solid base for transparent sections
                    child: Stack(
                      children: [
                // ── Bolder Warm Gradient Background (Stretches behind banners) ──
                Positioned(
                  top: 0, left: 0, right: 0, height: 420,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFFF7A45), // Deep vibrant bright orange
                          Color(0xFFFF9D73), // Warm bright peach
                          Color(0xFFF5F5F3), // Fades completely into the background color
                        ],
                        stops: [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
                // ── Parallax Topo Lines (Expanded coverage) ──
                Positioned(
                  top: 0, left: 0, right: 0, height: 420,
                  child: AnimatedBuilder(
                    animation: _headerParallaxController,
                    builder: (context, _) => CustomPaint(
                      painter: _HeaderTopoPainter(
                        animationValue: _headerParallaxController.value,
                      ),
                    ),
                  ),
                ),
                // ── Main Page Content ──
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(context),
                    _buildLiveBanner(context),
                    const SizedBox(height: 12),
                    _buildNewRoomCard(context),
                    const SizedBox(height: 20),
                    _buildMyGroupSection(context),
                    const SizedBox(height: 20),
                    _buildRecentRoomsSection(context),
                    const SizedBox(height: 100),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ],
),
      ),
    );
  }

  // ── HEADER ──
  Widget _buildHeader(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // ── Static subtle circles ──
        Positioned(
          right: -30, top: -20,
          child: Container(
            width: 140, height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.1), width: 1.5),
            ),
          ),
        ),
        Positioned(
          right: -10, top: 0,
          child: Container(
            width: 100, height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.08), width: 1.5),
            ),
          ),
        ),
        // ── Main content ──
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1 – Greeting + avatar cluster
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: BlocBuilder<ProfileBloc, ProfileState>(
                      builder: (context, state) {
                        String name = 'Trekker';
                        if (state is ProfileLoaded) name = state.user.displayName.split(' ').first;
                        if (state is ProfileUpdating) name = state.user.displayName.split(' ').first;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(children: [
                                TextSpan(
                                  text: '${_getGreeting()}, ',
                                  style: AppTextStyles.displayMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 22,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                                TextSpan(
                                  text: name,
                                  style: AppTextStyles.displayMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 22,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'TrekSync',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: Colors.white.withOpacity(0.8),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Avatar + notification bell + active badge
                  BlocBuilder<ProfileBloc, ProfileState>(
                    builder: (context, state) {
                      String? avatarUrl;
                      if (state is ProfileLoaded) avatarUrl = state.user.avatarUrl;
                      if (state is ProfileUpdating) avatarUrl = state.user.avatarUrl;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Notification bell
                          Positioned(
                            top: -4, left: -22,
                            child: AnimatedBuilder(
                              animation: _bellController,
                              builder: (_, __) => Transform.rotate(
                                angle: _hasAlert
                                    ? (math.sin(_bellController.value * math.pi * 2)) * 0.3
                                    : 0,
                                child: GestureDetector(
                                  onTap: () => setState(() => _hasAlert = false),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Icon(
                                        Icons.notifications_rounded,
                                        color: _hasAlert
                                            ? Colors.white
                                            : Colors.white.withOpacity(0.6),
                                        size: 22,
                                      ),
                                      if (_hasAlert)
                                        Positioned(
                                          top: -2, right: -2,
                                          child: Container(
                                            width: 8, height: 8,
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.red.withOpacity(0.5),
                                                  blurRadius: 4,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Avatar circle
                          GestureDetector(
                            onTap: () async {
                              await context.push('/profile');
                              if (context.mounted) context.read<GroupBloc>().add(const GroupsLoadRequested());
                            },
                            child: Container(
                              width: 50, height: 50,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                              ),
                              child: ClipOval(
                                child: avatarUrl != null
                                    ? Image.network(avatarUrl, fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => _defaultAvatar())
                                    : _defaultAvatar(),
                              ),
                            ),
                          ),
                          // Active members pill
                          Positioned(
                            bottom: -6, right: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2ECC71),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(color: Colors.green.withOpacity(0.4), blurRadius: 6),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5, height: 5,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Text(
                                    '4',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Row 2 – Environmental data strip
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _EnvChip(label: _altTemp),
                    const SizedBox(width: 8),
                    _EnvChip(label: _getSunInfo()),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Row 3 – Tappable motivational quote
              GestureDetector(
                onTap: () => setState(() => _quoteIndex = (_quoteIndex + 1) % _quotes.length),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2), // Translucent white overlay
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _quotes[_quoteIndex],
                          style: AppTextStyles.bodySmall.copyWith(
                            color: Colors.white.withOpacity(0.9),
                            fontWeight: FontWeight.w500,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.refresh_rounded,
                          size: 14, color: Colors.white.withOpacity(0.7)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ],
    );
  }

  Widget _defaultAvatar() {
    return Container(
      color: Colors.white.withOpacity(0.2),
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 28),
    );
  }

  // ── LIVE BANNER ──
  Widget _buildLiveBanner(BuildContext context) {
    return BlocBuilder<RoomBloc, RoomState>(
      buildWhen: (previous, current) => ModalRoute.of(context)?.isCurrent == true,
      builder: (context, state) {
        RoomModel? activeRoom;

        // Check if there is an active room in the current state
        if (state is RoomLoaded && state.room.status == 'active') {
          activeRoom = state.room;
        } else if (state is RoomCreated && state.room.status == 'active') {
          activeRoom = state.room;
        } else if (state is RoomJoined && state.room.status == 'active') {
          activeRoom = state.room;
        } else if (state is GroupRoomsLoaded) {
          try {
            activeRoom = state.rooms.firstWhere((r) => r.status == 'active');
          } catch (_) {}
        }

        // Show live banner only if an active room exists
        if (activeRoom == null) return const SizedBox.shrink();

        return Center(
          child: GestureDetector(
            onTap: () {
              context.push('/room/${activeRoom!.id}/map');
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)],
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFD84315), width: 1.5), // Dark orange border
                boxShadow: [
                  BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10, height: 10,
                    decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text('LIVE: ACTIVE TREK',
                      style: AppTextStyles.labelLarge.copyWith(color: Colors.white, letterSpacing: 1.2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.map_rounded, color: Colors.white, size: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ── NEW ROOM CARD ──
  Widget _buildNewRoomCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: () => context.push('/group/create'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: double.infinity,
            height: 95, // Slightly more compact
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF9A6C), Color(0xFFFF6B35)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD84315), width: 1.5), // Dark orange border
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Topographic contour lines
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _topoController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: _TopoPainter(animationValue: _topoController.value),
                      );
                    },
                  ),
                ),
                // Content
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // New Room button
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white, width: 1.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Create Group',
                                      style: AppTextStyles.labelLarge.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    color: AppColors.primary,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Invite Group button
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              _showJoinSheet(context);
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white, width: 1.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                'Join',
                                style: AppTextStyles.labelLarge.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── MY GROUP SECTION ──
  Widget _buildMyGroupSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('My Group', style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold)),
              GestureDetector(
                onTap: () {
                  final state = context.read<GroupBloc>().state;
                  if (state is GroupsLoaded && state.groups.isNotEmpty) {
                    context.push('/group/${state.groups.first.id}/members');
                  }
                },
                child: Text('Manage', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          BlocBuilder<GroupBloc, GroupState>(
            buildWhen: (previous, current) => ModalRoute.of(context)?.isCurrent == true,
            builder: (context, state) {
              if (state is GroupLoading) return const Center(child: CircularProgressIndicator(color: AppColors.primary));
              if (state is GroupsLoaded && state.groups.isNotEmpty) {
                return SizedBox(
                  height: 85,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: state.groups.length > 5 ? 5 : state.groups.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 16),
                    itemBuilder: (context, index) {
                      if (index == 4 && state.groups.length > 5) {
                        return _GroupMemberAvatar(
                          label: '+${state.groups.length - 4} More',
                          onTap: () {},
                        );
                      }
                      final group = state.groups[index];
                      return _GroupMemberAvatar(
                        label: group.name.length > 6 ? group.name.substring(0, 6) : group.name,
                        avatarUrl: group.avatarUrl,
                        onTap: () async {
                          await context.push('/group/${group.id}');
                          if (context.mounted) context.read<GroupBloc>().add(const GroupsLoadRequested());
                        },
                      );
                    },
                  ),
                );
              }
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('No groups yet', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ── RECENT ROOMS ──
  Widget _buildRecentRoomsSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recent Rooms', style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold)),
              Icon(Icons.history_rounded, color: AppColors.primary, size: 24),
            ],
          ),
          const SizedBox(height: 14),
          BlocBuilder<GroupBloc, GroupState>(
            buildWhen: (previous, current) => ModalRoute.of(context)?.isCurrent == true,
            builder: (context, state) {
              if (state is GroupsLoaded && state.groups.isNotEmpty) {
                final rooms = state.groups.take(3).toList();
                return Column(
                  children: rooms.map((g) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _RecentRoomCard(group: g),
                  )).toList(),
                );
              }
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.explore_off_rounded, size: 48, color: AppColors.onSurfaceMuted.withOpacity(0.4)),
                      const SizedBox(height: 8),
                      Text('No recent rooms', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ── BOTTOM NAV ──
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onBottomNavTapped,
          elevation: 0,
          backgroundColor: Colors.transparent,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.onSurfaceMuted.withOpacity(0.5),
          selectedLabelStyle: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold),
          unselectedLabelStyle: AppTextStyles.labelSmall,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
            BottomNavigationBarItem(icon: Icon(Icons.map_rounded), label: 'Map'),
            BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
            BottomNavigationBarItem(icon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
        ),
      ),
    );
  }

  // ── JOIN SHEET ──
  void _showJoinSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          decoration: const BoxDecoration(color: AppColors.surface, borderRadius: AppRadii.borderL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(margin: const EdgeInsets.only(top: 12), width: 40, height: 4,
                decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
              Padding(
                padding: const EdgeInsets.all(AppSizes.spacingXL),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Join via Code', textAlign: TextAlign.center,
                      style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSizes.spacingXL),
                    _JoinOptionBox(icon: Icons.group_add_rounded, title: 'Join a Group',
                      subtitle: 'Enter a group invite code', color: AppColors.primary,
                      onTap: () { Navigator.pop(context); _showCodeInputDialog(context, isGroup: true); }),
                    const SizedBox(height: AppSizes.spacingM),
                    _JoinOptionBox(icon: Icons.meeting_room_rounded, title: 'Join a Room',
                      subtitle: 'Enter a live tracking room code', color: AppColors.accent,
                      onTap: () { Navigator.pop(context); _showCodeInputDialog(context, isGroup: false); }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCodeInputDialog(BuildContext context, {required bool isGroup}) {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderL),
        title: Text(isGroup ? 'Join Group' : 'Join Room', style: AppTextStyles.headlineMedium),
        content: Form(
          key: formKey,
          child: AppTextField(
            label: '', controller: controller,
            hintText: isGroup ? 'ABC123' : 'XYZ789',
            validator: isGroup ? Validators.validateInviteCode : Validators.validateRoomCode,
            textCapitalization: TextCapitalization.characters, maxLength: 6,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted))),
          ElevatedButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              final code = controller.text.trim().toUpperCase();
              Navigator.pop(dialogContext);
              if (isGroup) {
                context.read<GroupBloc>().add(GroupJoinByCodeRequested(code));
              } else {
                context.read<RoomBloc>().add(RoomJoinByCodeRequested(code));
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderM),
            ),
            child: const Text('Join', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

// ── MEMBER AVATAR WIDGET ──
class _GroupMemberAvatar extends StatelessWidget {
  final String label;
  final String? avatarUrl;
  final VoidCallback onTap;
  const _GroupMemberAvatar({required this.label, this.avatarUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.primary.withOpacity(0.3), width: 2),
              color: AppColors.primary.withOpacity(0.1),
              image: avatarUrl != null
                  ? DecorationImage(image: NetworkImage(avatarUrl!), fit: BoxFit.cover)
                  : null,
            ),
            child: avatarUrl == null
                ? Center(child: Text(label.substring(0, label.length > 2 ? 2 : label.length).toUpperCase(),
                    style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)))
                : null,
          ),
          const SizedBox(height: 6),
          Text(label, style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w500),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

// ── RECENT ROOM CARD ──
class _RecentRoomCard extends StatelessWidget {
  final GroupModel group;
  const _RecentRoomCard({required this.group});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        await context.push('/group/${group.id}');
        if (context.mounted) context.read<GroupBloc>().add(const GroupsLoadRequested());
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Row(
          children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFF2C8C7C),
                borderRadius: BorderRadius.circular(12),
                image: group.avatarUrl != null
                    ? DecorationImage(image: NetworkImage(group.avatarUrl!), fit: BoxFit.cover)
                    : null,
              ),
              child: group.avatarUrl == null
                  ? const Icon(Icons.terrain_rounded, color: Colors.white, size: 28)
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(group.name,
                    style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(group.description ?? 'Active expedition',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Row(
              children: [
                Icon(Icons.terrain_rounded, color: AppColors.onSurfaceMuted.withOpacity(0.5), size: 20),
                const SizedBox(width: 8),
                Icon(Icons.location_on_rounded, color: AppColors.onSurfaceMuted.withOpacity(0.5), size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── JOIN OPTION BOX ──
class _JoinOptionBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const _JoinOptionBox({required this.icon, required this.title, required this.subtitle, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.borderM,
      child: Container(
        padding: const EdgeInsets.all(AppSizes.spacingM),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.border.withOpacity(0.5)),
          borderRadius: AppRadii.borderM,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSizes.spacingM),
              decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: AppRadii.borderM),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: AppSizes.spacingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: AppColors.onSurfaceMuted.withOpacity(0.5), size: 16),
          ],
        ),
      ),
    );
  }
}

// ── TOPOGRAPHIC CONTOUR PAINTER ──
class _TopoPainter extends CustomPainter {
  final double animationValue;
  _TopoPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Draw subtle moving curved contour lines
    for (int i = 0; i < 4; i++) {
      final path = Path();
      // Shift start Y based on animation and index
      final yOffset = size.height * 0.15 + (i * 22.0);
      
      path.moveTo(-20, yOffset);
      path.quadraticBezierTo(
        size.width * 0.25, yOffset - 15 + (i * 5) + (animationValue * 10),
        size.width * 0.5 + (animationValue * 20), yOffset + 8 - (animationValue * 12),
      );
      path.quadraticBezierTo(
        size.width * 0.75, yOffset + 25 - (i * 3) + (animationValue * 8),
        size.width + 20, yOffset - 8 + (i * 6),
      );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TopoPainter oldDelegate) => 
      oldDelegate.animationValue != animationValue;
}

// ── ENV CHIP ──
class _EnvChip extends StatelessWidget {
  final String label;
  const _EnvChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2), // Translucent white
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ── HEADER PARALLAX TOPO PAINTER ──
class _HeaderTopoPainter extends CustomPainter {
  final double animationValue;
  _HeaderTopoPainter({required this.animationValue});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    // Slow, visible topographic contour lines drifting across the header
    for (int i = 0; i < 6; i++) {
      final path = Path();
      final t = animationValue;
      final yBase = size.height * (0.1 + i * 0.16);
      final drift = math.sin((t * 2 * math.pi) + (i * 1.1)) * 14.0;

      path.moveTo(-30, yBase + drift);
      path.cubicTo(
        size.width * 0.2,
        yBase + drift - 18 + math.cos(t * math.pi + i) * 14,
        size.width * 0.6,
        yBase + drift + 20 - math.sin(t * math.pi * 1.2 + i) * 12,
        size.width + 30,
        yBase + drift - 10 + math.cos(t * math.pi * 0.8 + i * 0.6) * 10,
      );
      canvas.drawPath(path, paint);
    }

    // Secondary faint ring pass for depth
    final paintB = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (int i = 0; i < 3; i++) {
      final t = animationValue;
      final cx = size.width * (0.3 + i * 0.3) +
          math.sin(t * 2 * math.pi + i) * 20;
      final cy = size.height * 0.5 +
          math.cos(t * 2 * math.pi + i) * 10;
      canvas.drawCircle(
          Offset(cx, cy), 30.0 + i * 18, paintB);
    }
  }

  @override
  bool shouldRepaint(covariant _HeaderTopoPainter old) =>
      old.animationValue != animationValue;
}
