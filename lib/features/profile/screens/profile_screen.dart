// lib/features/profile/screens/profile_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../bloc/profile_bloc.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/empty_state.dart';
import 'package:share_plus/share_plus.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthUnauthenticated) {
          context.go('/login');
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA), // Clean off-white
        body: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            return CustomScrollView(
              slivers: [
                _buildAppBar(context),
                SliverToBoxAdapter(
                  child: _buildBody(context, state),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return SliverAppBar(
      backgroundColor: const Color(0xFFF8F9FA),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      pinned: true,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12.0),
        child: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.secondary, size: 18),
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12.0),
          child: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
              ),
              child: const Icon(Icons.settings_rounded, color: AppColors.secondary, size: 18),
            ),
            onPressed: () => context.push('/settings'),
          ),
        ),
      ],
      title: Text(
        'Profile',
        style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.w900, color: AppColors.secondary),
      ),
      centerTitle: true,
    );
  }

  Widget _buildBody(BuildContext context, ProfileState state) {
    if (state is ProfileLoaded) {
      return _ProfileBody(state: state);
    }
    if (state is ProfileError) {
      return Padding(
        padding: const EdgeInsets.only(top: 100),
        child: ErrorStateWidget(
          message: state.message,
          onRetry: () => context.read<ProfileBloc>().add(const ProfileLoadRequested()),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: ShimmerLoading.profile(),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final ProfileLoaded state;
  const _ProfileBody({required this.state});

  @override
  Widget build(BuildContext context) {
    final user = state.user;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          
          // ── Avatar & Name Section ──
          _buildAvatarHub(user.avatarUrl),
          const SizedBox(height: 20),
          Text(
            user.displayName,
            style: AppTextStyles.displayMedium.copyWith(
              color: AppColors.secondary,
              fontWeight: FontWeight.w900,
              fontSize: 28,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'TrekSync Member',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.onSurfaceMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          
          const SizedBox(height: 32),

          // ── Action Buttons ──
          Row(
            children: [
              Expanded(
                child: _buildPrimaryAction(
                  context,
                  icon: Icons.edit_rounded,
                  label: 'Edit Profile',
                  onTap: () => context.push('/profile-setup'),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildSecondaryAction(
                  context,
                  icon: Icons.share_rounded,
                  label: 'Share Profile',
                  onTap: () {
                    Share.share('Check out my TrekSync profile: treksync://profile/${user.id}');
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),

          // ── User Information Card ──
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ABOUT', style: AppTextStyles.labelSmall.copyWith(color: AppColors.secondary.withOpacity(0.5), fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                const SizedBox(height: 16),
                Text(
                  user.bio?.isNotEmpty == true ? user.bio! : 'No bio provided. Write something about your adventures!',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: user.bio?.isNotEmpty == true ? AppColors.secondary : AppColors.onSurfaceMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(color: Color(0xFFF0F0F0), height: 1),
                const SizedBox(height: 24),
                
                Text('CONTACT INFO', style: AppTextStyles.labelSmall.copyWith(color: AppColors.secondary.withOpacity(0.5), fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                const SizedBox(height: 16),
                _buildInfoRow(icon: Icons.email_outlined, label: 'Email', value: user.email),
                const SizedBox(height: 16),
                _buildInfoRow(icon: Icons.phone_outlined, label: 'Phone', value: user.phone?.isNotEmpty == true ? user.phone! : 'Not set'),
              ],
            ),
          ),
          
          const SizedBox(height: 32),

          // ── Danger Zone ──
          GestureDetector(
            onTap: () => _signOut(context),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.red.withOpacity(0.2)),
                boxShadow: [
                  BoxShadow(color: Colors.red.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.logout_rounded, color: Colors.red.shade400, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Sign Out',
                    style: TextStyle(
                      color: Colors.red.shade500,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 60),
        ],
      ),
    );
  }

  Widget _buildAvatarHub(String? avatarUrl) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Outer Glow
        Container(
          width: 140, height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.08),
          ),
        ),
        // Inner Glow
        Container(
          width: 120, height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withOpacity(0.12),
          ),
        ),
        // Profile Image
        Container(
          width: 100, height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))],
            image: avatarUrl != null
                ? DecorationImage(image: NetworkImage(avatarUrl), fit: BoxFit.cover)
                : null,
          ),
          child: avatarUrl == null
              ? const Icon(Icons.person_rounded, size: 48, color: AppColors.onSurfaceMuted)
              : null,
        ),
        // Status Badge
        Positioned(
          bottom: 16, right: 16,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF2ECC71),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)],
            ),
            child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryAction(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFF8A65), Color(0xFFFF6E40)]),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: const Color(0xFFFF8A65).withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 8)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryAction(BuildContext context, {required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.secondary, size: 18),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({required IconData icon, required String label, required String value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.labelMedium.copyWith(color: AppColors.onSurfaceMuted)),
              const SizedBox(height: 2),
              Text(value, style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600, color: AppColors.secondary)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.onSurfaceMuted)),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('Sign Out', style: TextStyle(color: Colors.red.shade600, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      // Clear Hive cache on sign out
      await HiveService.appPrefs.clear();
      await HiveService.locationCache.clear();
      if (context.mounted) {
        context.read<AuthBloc>().add(const SignOutRequested());
      }
    }
  }
}
