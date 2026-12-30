// lib/features/profile/screens/profile_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../bloc/profile_bloc.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/widgets/lake.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';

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
      child: LakePage(
        title: 'Profile',
        trailing: LakeRoundButton(
          icon: LucideIcons.settings,
          label: 'Settings',
          onTap: () => context.push('/settings'),
        ),
        body: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            if (state is ProfileLoaded) return _ProfileBody(state: state);
            if (state is ProfileError) {
              return ErrorStateWidget(
                message: state.message,
                onRetry: () => context
                    .read<ProfileBloc>()
                    .add(const ProfileLoadRequested()),
              );
            }
            return ShimmerLoading.profile();
          },
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final ProfileLoaded state;
  const _ProfileBody({required this.state});

  @override
  Widget build(BuildContext context) {
    final user = state.user;
    final hasBio = user.bio?.isNotEmpty == true;
    final muted =
        AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: Image.asset('assets/illustrations/7.webp',
              height: 200, fit: BoxFit.cover),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            LakeAvatar(url: user.avatarUrl, id: user.id, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.displayName,
                      style: AppTextStyles.displayLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text('SyncMe member', style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          hasBio
              ? user.bio!
              : 'No bio provided. Write something about your adventures!',
          style: hasBio ? AppTextStyles.bodyLarge : muted,
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: () => context.push('/profile-setup'),
          icon: const Icon(LucideIcons.pencil, size: 20),
          label: const Text('Edit Profile'),
        ),
        const SizedBox(height: 24),
        const LakeLabel('Contact info'),
        LakeRow(icon: LucideIcons.mail, title: 'Email', subtitle: user.email),
        const SizedBox(height: 8),
        LakeRow(
          icon: LucideIcons.phone,
          title: 'Phone',
          subtitle: user.phone?.isNotEmpty == true ? user.phone! : 'Not set',
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            onPressed: () => _signOut(context),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.error,
                minimumSize: const Size(120, 48)),
            icon: const Icon(LucideIcons.logOut, size: 20),
            label: const Text('Sign Out'),
          ),
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<AuthBloc>().add(const SignOutRequested());
    }
  }
}
