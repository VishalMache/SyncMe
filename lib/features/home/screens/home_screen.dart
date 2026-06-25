// lib/features/home/screens/home_screen.dart
import 'dart:math' as math;
import 'dart:ui';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
import '../../../core/widgets/empty_state.dart';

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
  bool _hasAlert = true;
  List<RoomModel> _recentRooms = [];
  String _currentQuote = '"Mountains are calling — go!"';

  String _altitude = '-- m';
  String _coordinates = '--, --';
  String _temperature = '--°C';
  String _sunInfo = 'Sunset in --h --m';
  bool _isLoadingWeather = false;

  Future<void> _fetchWeatherAndLocation() async {
    if (_isLoadingWeather) return;
    setState(() => _isLoadingWeather = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw Exception('Location disabled');

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) throw Exception('Permission denied');
      }
      if (permission == LocationPermission.deniedForever) throw Exception('Permission permanently denied');

      Position? position = await Geolocator.getLastKnownPosition();
      if (position == null) {
        position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.low,
          timeLimit: const Duration(seconds: 5),
        );
      }
      
      setState(() {
        _altitude = '${position!.altitude.round()}m';
        _coordinates = '${position!.latitude.toStringAsFixed(3)}, ${position!.longitude.toStringAsFixed(3)}';
      });

      final url = Uri.parse('https://api.open-meteo.com/v1/forecast?latitude=${position.latitude}&longitude=${position.longitude}&current=temperature_2m&daily=sunrise,sunset&timezone=auto');
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final temp = data['current']['temperature_2m'].round();
        
        final todaySunriseStr = data['daily']['sunrise'][0];
        final todaySunsetStr = data['daily']['sunset'][0];
        final tomorrowSunriseStr = data['daily']['sunrise'][1];
        
        final now = DateTime.now();
        final sunrise = DateTime.parse(todaySunriseStr);
        final sunset = DateTime.parse(todaySunsetStr);
        final tomorrowSunrise = DateTime.parse(tomorrowSunriseStr);
        
        String newSunInfo = '';
        if (now.isBefore(sunrise)) {
          final diff = sunrise.difference(now);
          newSunInfo = 'Sunrise in ${diff.inHours}h ${diff.inMinutes % 60}m';
        } else if (now.isBefore(sunset)) {
          final diff = sunset.difference(now);
          newSunInfo = 'Sunset in ${diff.inHours}h ${diff.inMinutes % 60}m';
        } else {
          final diff = tomorrowSunrise.difference(now);
          newSunInfo = 'Sunrise in ${diff.inHours}h ${diff.inMinutes % 60}m';
        }

        setState(() {
          _temperature = '$temp°C';
          _sunInfo = newSunInfo;
        });
      }
    } catch (e) {
      debugPrint('Weather fetch error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingWeather = false);
      }
    }
  }

  Future<void> _fetchQuote() async {
    try {
      final url = Uri.parse('https://zenquotes.io/api/random');
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List && data.isNotEmpty) {
          setState(() {
            _currentQuote = '"${data[0]['q']}" — ${data[0]['a']}';
          });
        }
      }
    } catch (e) {
      debugPrint('Quote fetch error: $e');
    }
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.secondary, size: 14),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.secondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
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
    context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
    _fetchWeatherAndLocation();
    _fetchQuote();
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
      context.push('/chat');
    } else if (index == 2) {
      context.push('/settings');
    } else if (index == 3) {
      await context.push('/profile');
      if (mounted) {
        context.read<GroupBloc>().add(const GroupsLoadRequested());
        context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
      }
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
              if (state is MyRecentRoomsLoaded) {
                setState(() => _recentRooms = state.rooms);
              } else if (state is RoomJoined) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Joined room successfully!')),
                );
                context.push('/room/${state.room.id}').then((_) {
                  if (context.mounted) {
                    context.read<GroupBloc>().add(const GroupsLoadRequested());
                    context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
                  }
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
                  await Future.wait([
                    _fetchWeatherAndLocation(),
                    _fetchQuote(),
                  ]);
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
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Divider(color: Colors.grey.withOpacity(0.2), thickness: 1, height: 1),
                    ),
                    const SizedBox(height: 20),
                    _buildMyGroupSection(context),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Divider(color: Colors.grey.withOpacity(0.2), thickness: 1, height: 1),
                    ),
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
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Combined Top Row: Greeting (Left) and Profile/Notification (Right)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Greeting section
                  Expanded(
                    child: BlocBuilder<ProfileBloc, ProfileState>(
                      builder: (context, state) {
                        String name = 'Trekker';
                        if (state is ProfileLoaded) name = state.user.displayName.split(' ').first;
                        if (state is ProfileUpdating) name = state.user.displayName.split(' ').first;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_getGreeting()},',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.secondary.withOpacity(0.8),
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              name,
                              style: AppTextStyles.displayMedium.copyWith(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w900,
                                fontSize: 32,
                                letterSpacing: -0.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  
                  const SizedBox(width: 12),

                  // Avatar + Notification Bell section
                  BlocBuilder<ProfileBloc, ProfileState>(
                    builder: (context, state) {
                      String? avatarUrl;
                      if (state is ProfileLoaded) avatarUrl = state.user.avatarUrl;
                      if (state is ProfileUpdating) avatarUrl = state.user.avatarUrl;
                      
                      return Row(
                        children: [
                          // Notification bell
                          AnimatedBuilder(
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
                                          ? AppColors.secondary
                                          : AppColors.secondary.withOpacity(0.6),
                                      size: 26,
                                    ),
                                    if (_hasAlert)
                                      Positioned(
                                        top: -2, right: -2,
                                        child: Container(
                                          width: 9, height: 9,
                                          decoration: BoxDecoration(
                                            color: Colors.redAccent,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: const Color(0xFFFF7A45), width: 1.5),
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
                          const SizedBox(width: 16),
                          // Avatar circle
                          GestureDetector(
                            onTap: () async {
                              await context.push('/profile');
                              if (context.mounted) context.read<GroupBloc>().add(const GroupsLoadRequested());
                            },
                            child: Container(
                              width: 46, height: 46,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.secondary.withOpacity(0.5), width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.12),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: avatarUrl != null
                                    ? Image.network(
                                        avatarUrl, 
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => _defaultAvatar(),
                                      )
                                    : _defaultAvatar(),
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
              
              // Information List (Weather, Location, Quote)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _buildInfoChip(Icons.my_location_rounded, _coordinates),
                      const SizedBox(width: 8),
                      _buildInfoChip(Icons.terrain_rounded, _altitude),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildInfoChip(Icons.wb_sunny_rounded, _temperature),
                      const SizedBox(width: 8),
                      _buildInfoChip(Icons.wb_twilight_rounded, _sunInfo),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Tappable Quote
                  GestureDetector(
                    onTap: () => _fetchQuote(),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.format_quote_rounded, color: AppColors.onSurfaceMuted, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _currentQuote,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.secondary.withOpacity(0.8),
                              fontWeight: FontWeight.w500,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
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
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 20, offset: const Offset(0, 8)),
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
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 25,
                  offset: const Offset(0, 10),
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
                    _showManageGroupsSheet(context, state.groups);
                  } else if (state is GroupsLoaded && state.groups.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('You have no groups to manage.')),
                    );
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
              if (state is GroupLoading) return const SizedBox(height: 85, child: Center(child: CircularProgressIndicator(color: AppColors.primary)));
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
              return Row(
                children: [
                  ...List.generate(3, (i) => Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Container(
                      width: 56, height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey.withOpacity(0.1),
                      ),
                      child: Icon(Icons.person_add_alt_1_rounded, color: Colors.grey.withOpacity(0.3), size: 24),
                    ),
                  )),
                  GestureDetector(
                    onTap: () => context.push('/group/create'),
                    child: Container(
                      width: 56, height: 56,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: const Color(0xFFFF8A65).withOpacity(0.3), blurRadius: 12, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
                    ),
                  ),
                ],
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
          if (_recentRooms.isNotEmpty)
            Column(
              children: _recentRooms.take(3).map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _RecentRoomCard(room: r, onReturn: () {
                  if (mounted) context.read<RoomBloc>().add(const MyRecentRoomsLoadRequested());
                }),
              )).toList(),
            )
          else
            GestureDetector(
              onTap: () => _showJoinSheet(context),
              child: _GhostRoomCard(),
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
            BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_rounded), label: 'Chat'),
            BottomNavigationBarItem(icon: Icon(Icons.settings_rounded), label: 'Settings'),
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
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 30, offset: const Offset(0, 10)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              Container(width: 48, height: 5, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10))),
              Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Join Expedition', textAlign: TextAlign.center,
                      style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary)),
                    const SizedBox(height: 32),
                    _JoinOptionBox(
                      icon: Icons.group_add_rounded, 
                      title: 'Join a Group',
                      subtitle: 'Enter a group invite code', 
                      color: const Color(0xFFFF8A65),
                      onTap: () { Navigator.pop(context); _showCodeInputDialog(context, isGroup: true); }
                    ),
                    const SizedBox(height: 16),
                    _JoinOptionBox(
                      icon: Icons.meeting_room_rounded, 
                      title: 'Join a Room',
                      subtitle: 'Enter a live tracking room code', 
                      color: AppColors.primary,
                      onTap: () { Navigator.pop(context); _showCodeInputDialog(context, isGroup: false); }
                    ),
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
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 30, offset: const Offset(0, 10)),
            ],
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(isGroup ? Icons.group_add_rounded : Icons.meeting_room_rounded, color: AppColors.primary, size: 32),
                ),
                const SizedBox(height: 20),
                Text(isGroup ? 'Join Group' : 'Join Room', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary)),
                const SizedBox(height: 8),
                Text(
                  isGroup ? 'Enter the 6-character group invite code.' : 'Enter the 6-character room tracking code.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                ),
                const SizedBox(height: 24),
                AppTextField(
                  label: 'Invite Code', 
                  controller: controller,
                  hintText: isGroup ? 'ABC123' : 'XYZ789',
                  validator: isGroup ? Validators.validateInviteCode : Validators.validateRoomCode,
                  textCapitalization: TextCapitalization.characters, 
                  maxLength: 6,
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted, fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (!formKey.currentState!.validate()) return;
                          final code = controller.text.trim().toUpperCase();
                          Navigator.pop(dialogContext);
                          if (isGroup) {
                            context.read<GroupBloc>().add(GroupJoinByCodeRequested(code));
                          } else {
                            context.read<RoomBloc>().add(RoomJoinByCodeRequested(code));
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(color: const Color(0xFFFF8A65).withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 4)),
                            ],
                          ),
                          child: const Center(
                            child: Text('Join', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── MANAGE GROUPS SHEET ──
  void _showManageGroupsSheet(BuildContext context, List<GroupModel> groups) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 30, offset: const Offset(0, 10))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 16),
                Container(width: 48, height: 5, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10))),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Manage Groups', textAlign: TextAlign.center,
                        style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary)),
                      const SizedBox(height: 24),
                      if (groups.isEmpty)
                        Text('No groups found.', textAlign: TextAlign.center, style: AppTextStyles.bodyMedium)
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: groups.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (itemContext, index) {
                            final group = groups[index];
                            final currentUid = Supabase.instance.client.auth.currentUser?.id;
                            final isOwner = group.ownerId == currentUid;
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: AppColors.primary.withOpacity(0.1),
                                    backgroundImage: group.avatarUrl != null ? NetworkImage(group.avatarUrl!) : null,
                                    child: group.avatarUrl == null
                                        ? Text(group.name.substring(0, 1).toUpperCase(), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold))
                                        : null,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(group.name, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                        Text(isOwner ? 'Owner' : 'Member', style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted)),
                                      ],
                                    ),
                                  ),
                                  if (isOwner)
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                                      tooltip: 'Delete Group',
                                      onPressed: () {
                                        Navigator.pop(itemContext);
                                        _confirmDeleteGroup(context, group);
                                      },
                                    )
                                  else
                                    IconButton(
                                      icon: const Icon(Icons.exit_to_app_rounded, color: Colors.orange),
                                      tooltip: 'Leave Group',
                                      onPressed: () {
                                        Navigator.pop(itemContext);
                                        _confirmLeaveGroup(context, group);
                                      },
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteGroup(BuildContext context, GroupModel group) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Group'),
        content: Text('Are you sure you want to delete "${group.name}"? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              context.read<GroupBloc>().add(GroupDeleteRequested(group.id));
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _confirmLeaveGroup(BuildContext context, GroupModel group) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave Group'),
        content: Text('Are you sure you want to leave "${group.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              final uid = Supabase.instance.client.auth.currentUser?.id;
              if (uid != null) {
                context.read<GroupBloc>().add(GroupMemberRemoveRequested(groupId: group.id, userId: uid));
                Future.delayed(const Duration(milliseconds: 500), () {
                  if (context.mounted) {
                    context.read<GroupBloc>().add(const GroupsLoadRequested());
                  }
                });
              }
            },
            child: const Text('Leave', style: TextStyle(color: Colors.orange)),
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
  final RoomModel room;
  final VoidCallback? onReturn;
  const _RecentRoomCard({required this.room, this.onReturn});

  @override
  Widget build(BuildContext context) {
    final isActive = room.status == 'active';
    final isPending = room.status == 'pending';
    return GestureDetector(
      onTap: () async {
        await context.push('/room/${room.id}');
        onReturn?.call();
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
                color: isActive ? const Color(0xFF2C8C7C) : const Color(0xFF5A6A85),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isActive ? Icons.radio_button_checked_rounded : Icons.meeting_room_outlined,
                color: Colors.white, size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.name,
                    style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(room.description ?? (isActive ? 'Live tracking session' : 'Trek session'),
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isActive
                    ? const Color(0xFF2ECC71).withOpacity(0.12)
                    : isPending
                        ? AppColors.primary.withOpacity(0.1)
                        : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isActive ? 'Live' : isPending ? 'Pending' : 'Ended',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isActive
                      ? const Color(0xFF2ECC71)
                      : isPending
                          ? AppColors.primary
                          : AppColors.onSurfaceMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── GHOST ROOM CARD ──
class _GhostRoomCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withOpacity(0.1), width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.meeting_room_outlined, color: Colors.grey.withOpacity(0.3), size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 120, height: 14,
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 180, height: 10,
                  decoration: BoxDecoration(color: Colors.grey.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.arrow_forward_ios_rounded, color: Colors.grey.withOpacity(0.2), size: 14),
        ],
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1), 
                borderRadius: BorderRadius.circular(14)
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w800, color: AppColors.secondary)),
                  const SizedBox(height: 4),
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
