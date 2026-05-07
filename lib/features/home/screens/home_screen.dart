// lib/features/home/screens/home_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../group/bloc/group_bloc.dart';
import '../../group/model/group_model.dart';
import '../../room/bloc/room_bloc.dart';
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

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    context.read<GroupBloc>().add(const GroupsLoadRequested());
  }

  void _onBottomNavTapped(int index) async {
    if (index == _currentIndex) return;

    if (index == 1) {
      // Create Group
      await context.push('/group/create');
      if (mounted) {
        context.read<GroupBloc>().add(const GroupsLoadRequested());
      }
    } else if (index == 2) {
      // Settings
      await context.push('/settings');
    } else if (index == 3) {
      // Profile
      await context.push('/profile');
      if (mounted) {
        context.read<GroupBloc>().add(const GroupsLoadRequested());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: _onBottomNavTapped,
            elevation: 0,
            backgroundColor: Colors.transparent,
            type: BottomNavigationBarType.fixed,
            showSelectedLabels: true,
            showUnselectedLabels: true,
            selectedItemColor: AppColors.primary,
            unselectedItemColor: AppColors.onSurfaceMuted.withOpacity(0.5),
            selectedLabelStyle: AppTextStyles.labelSmall.copyWith(fontWeight: FontWeight.bold),
            unselectedLabelStyle: AppTextStyles.labelSmall,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.dashboard_rounded),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.add_circle_rounded, size: 28),
                label: 'Create',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<RoomBloc, RoomState>(
            listener: (context, state) {
              if (state is RoomJoined) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Joined room successfully!')),
                );
                context.push('/room/${state.room.id}/lobby').then((_) {
                  if (context.mounted) {
                    context.read<GroupBloc>().add(const GroupsLoadRequested());
                  }
                });
              } else if (state is RoomError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: AppColors.error,
                  ),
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
                  SnackBar(
                    content: Text(state.message),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            },
          ),
        ],
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            _buildSliverAppBar(context),
            SliverToBoxAdapter(
              child: _buildHeroCard(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingL),
              sliver: SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.spacingM),
                  child: Text(
                    'My Expeditions',
                    style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            _buildGroupsList(context),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 140.0,
      floating: false,
      pinned: true,
      backgroundColor: AppColors.secondary,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: AppSizes.spacingL, bottom: 16),
        title: Text(
          'SyncUp',
          style: AppTextStyles.displayMedium.copyWith(color: Colors.white, fontSize: 22),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.secondary, AppColors.accent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
            Positioned(
              right: -50,
              top: -50,
              child: CircleAvatar(
                radius: 100,
                backgroundColor: Colors.white.withOpacity(0.05),
              ),
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.settings_rounded, color: Colors.white),
          tooltip: 'Settings',
          onPressed: () => context.push('/settings'),
        ),
        Padding(
          padding: const EdgeInsets.only(right: AppSizes.spacingM),
          child: GestureDetector(
            onTap: () async {
              await context.push('/profile');
              if (context.mounted) {
                context.read<GroupBloc>().add(const GroupsLoadRequested());
              }
            },
            child: const CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: Icon(Icons.person_rounded, size: 20, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.spacingL),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: AppRadii.borderXL,
          gradient: const LinearGradient(
            colors: [AppColors.primary, Color(0xFFFFAB91)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadii.borderXL,
          child: Stack(
            children: [
              Positioned(
                right: -20,
                bottom: -20,
                child: Icon(Icons.map_rounded, size: 120, color: Colors.white.withOpacity(0.2)),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSizes.spacingL),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ready to trek?',
                      style: AppTextStyles.headlineMedium.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: AppSizes.spacingXS),
                    Text(
                      'Join a group or room using an invite code to start tracking with your friends.',
                      style: AppTextStyles.bodyMedium.copyWith(color: Colors.white.withOpacity(0.9)),
                    ),
                    const SizedBox(height: AppSizes.spacingL),
                    ElevatedButton.icon(
                      onPressed: () => _showJoinSheet(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderL),
                        padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingL, vertical: 12),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.add_link_rounded, size: 20),
                      label: Text('Join via Code', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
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

  Widget _buildGroupsList(BuildContext context) {
    return BlocBuilder<GroupBloc, GroupState>(
      buildWhen: (previous, current) => ModalRoute.of(context)?.isCurrent == true,
      builder: (context, state) {
        if (state is GroupLoading || state is GroupInitial) {
          return SliverToBoxAdapter(child: ShimmerLoading.list());
        }

        if (state is GroupError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.spacingL),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 48),
                    const SizedBox(height: AppSizes.spacingM),
                    Text(state.message, style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
                    const SizedBox(height: AppSizes.spacingM),
                    AppButton.secondary(
                      label: 'Retry',
                      onPressed: () => context.read<GroupBloc>().add(const GroupsLoadRequested()),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (state is GroupsLoaded) {
          if (state.groups.isEmpty) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.spacingXL),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.group_outlined, size: 64, color: AppColors.onSurfaceMuted),
                      const SizedBox(height: AppSizes.spacingM),
                      Text('No Expeditions Yet', style: AppTextStyles.headlineMedium),
                      const SizedBox(height: AppSizes.spacingXS),
                      Text(
                        'Create a new group to invite your friends and track your treks together.',
                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSizes.spacingL, 0, AppSizes.spacingL, 100),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSizes.spacingM),
                    child: _GroupCard(group: state.groups[index]),
                  );
                },
                childCount: state.groups.length,
              ),
            ),
          );
        }

        return const SliverToBoxAdapter(child: SizedBox.shrink());
      },
    );
  }

  void _showJoinSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.borderL,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSizes.spacingXL),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Join via Code',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: AppSizes.spacingXL),
                    _JoinOptionBox(
                      icon: Icons.group_add_rounded,
                      title: 'Join a Group',
                      subtitle: 'Enter a group invite code',
                      color: AppColors.primary,
                      onTap: () {
                        Navigator.pop(context);
                        _showCodeInputDialog(context, isGroup: true);
                      },
                    ),
                    const SizedBox(height: AppSizes.spacingM),
                    _JoinOptionBox(
                      icon: Icons.meeting_room_rounded,
                      title: 'Join a Room',
                      subtitle: 'Enter a live tracking room code',
                      color: AppColors.accent,
                      onTap: () {
                        Navigator.pop(context);
                        _showCodeInputDialog(context, isGroup: false);
                      },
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
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.borderL),
        title: Text(isGroup ? 'Join Group' : 'Join Room', style: AppTextStyles.headlineMedium),
        content: Form(
          key: formKey,
          child: AppTextField(
            label: '',
            controller: controller,
            hintText: isGroup ? 'ABC123' : 'XYZ789',
            validator: isGroup ? Validators.validateInviteCode : Validators.validateRoomCode,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted)),
          ),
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

class _JoinOptionBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _JoinOptionBox({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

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
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSizes.spacingM),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: AppRadii.borderM,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: AppSizes.spacingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                  ),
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

class _GroupCard extends StatelessWidget {
  final GroupModel group;
  const _GroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.borderL,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadii.borderL,
          onTap: () async {
            await context.push('/group/${group.id}');
            if (context.mounted) {
              context.read<GroupBloc>().add(const GroupsLoadRequested());
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.spacingM),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withOpacity(0.1),
                    borderRadius: AppRadii.borderM,
                    image: group.avatarUrl != null
                        ? DecorationImage(
                            image: NetworkImage(group.avatarUrl!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: group.avatarUrl == null
                      ? const Icon(Icons.terrain_rounded, color: AppColors.secondary, size: 32)
                      : null,
                ),
                const SizedBox(width: AppSizes.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        group.description?.isNotEmpty == true
                            ? group.description!
                            : 'An active SyncUp expedition',
                        style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSizes.spacingS),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

