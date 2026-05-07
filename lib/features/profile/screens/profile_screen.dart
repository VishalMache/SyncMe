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
import '../../../core/widgets/app_cards.dart';
import '../../../core/widgets/app_buttons.dart';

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
      child: BlocBuilder<ProfileBloc, ProfileState>(
        builder: (context, state) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: const Text('Profile'),
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.settings_rounded),
                  tooltip: 'Settings',
                  onPressed: () => context.push('/settings'),
                ),
              ],
            ),
            body: _buildBody(context, state),
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, ProfileState state) {
    if (state is ProfileLoaded) {
      return _ProfileBody(state: state);
    }
    if (state is ProfileError) {
      return ErrorStateWidget(
        message: state.message,
        onRetry: () => context.read<ProfileBloc>().add(const ProfileLoadRequested()),
      );
    }
    return ShimmerLoading.profile();
  }
}

class _ProfileBody extends StatelessWidget {
  final ProfileLoaded state;
  const _ProfileBody({required this.state});

  @override
  Widget build(BuildContext context) {
    final user = state.user;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSizes.spacingL),
      child: Column(
        children: [
          // CRD-002: Header Card
          AppHeroCard(
            title: user.displayName,
            subtitle: user.bio ?? 'Explorer',
            trailing: CircleAvatar(
              radius: AppSizes.avatarMD,
              backgroundColor: Colors.white,
              backgroundImage: user.avatarUrl != null ? NetworkImage(user.avatarUrl!) : null,
              child: user.avatarUrl == null
                  ? Text(
                      (user.displayName.trim().isNotEmpty)
                          ? user.displayName.trim()[0].toUpperCase()
                          : 'U',
                      style: AppTextStyles.headlineMedium.copyWith(color: AppColors.primary),
                    )
                  : null,
            ),
            chips: [
              SizedBox(
                height: 36,
                child: OutlinedButton(
                  onPressed: () => context.push('/profile-setup'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white),
                  ),
                  child: const Text('Edit Profile'),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSizes.spacingXL),

          // Info card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InfoRow(
                  icon: Icons.email_rounded,
                  label: 'Email',
                  value: user.email,
                ),
                const Divider(height: AppSizes.spacingXL),
                _InfoRow(
                  icon: Icons.phone_rounded,
                  label: 'Phone',
                  value: user.phone ?? 'Not set',
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSizes.spacingSection),

          Text(
            'DANGER ZONE',
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.error,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: AppSizes.spacingM),

          AppButton.danger(
            label: 'Sign Out',
            icon: Icons.logout_rounded,
            onPressed: () => _signOut(context),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Sign Out', style: AppTextStyles.headlineMedium),
        content: Text('Are you sure you want to sign out?', style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out', style: TextStyle(color: AppColors.error)),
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

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: AppSizes.iconSM, color: AppColors.primary),
        const SizedBox(width: AppSizes.spacingS),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(color: AppColors.onSurfaceMuted),
              ),
              Text(
                value,
                style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
