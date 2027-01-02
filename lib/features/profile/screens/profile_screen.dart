// lib/features/profile/screens/profile_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../bloc/profile_bloc.dart';
import '../../auth/model/user_model.dart';
import '../../../core/widgets/shimmer_loading.dart';
import '../../../core/widgets/lake.dart';
import '../../settings/screens/settings_screen.dart' show LakeBlock;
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
        body: BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, state) {
            // Saving keeps the page on screen instead of the loading look.
            final user = switch (state) {
              ProfileLoaded(:final user) => user,
              ProfileUpdating(:final user) => user,
              ProfileUpdateSuccess(:final user) => user,
              ProfileError(:final user) => user,
              _ => null,
            };
            if (user != null) return _ProfileBody(user: user);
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
  final UserModel user;
  const _ProfileBody({required this.user});

  static const _arrow = Icon(LucideIcons.chevronRight,
      color: AppColors.onSurfaceMuted, size: 20);

  @override
  Widget build(BuildContext context) {
    final hasPhone = user.phone?.isNotEmpty == true;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        Row(
          children: [
            LakeAvatar(
                url: user.avatarUrl,
                id: user.id,
                name: user.displayName,
                size: 72),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.displayName,
                      style: AppTextStyles.displayMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(user.email,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.onSurfaceMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
        if (user.bio?.isNotEmpty == true) ...[
          const SizedBox(height: 20),
          Text(user.bio!, style: AppTextStyles.bodyLarge),
        ],
        const SizedBox(height: 28),
        LakeBlock(rows: [
          LakeRow(
            color: Colors.transparent,
            icon: LucideIcons.pencil,
            title: 'Edit profile',
            trailing: _arrow,
            onTap: () => context.push('/profile-setup'),
          ),
          LakeRow(
            color: Colors.transparent,
            icon: LucideIcons.phone,
            title: 'Phone',
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(hasPhone ? user.phone! : 'Not set',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.onSurfaceMuted)),
            ),
            onTap: hasPhone ? null : () => context.push('/profile-setup'),
          ),
          LakeRow(
            color: Colors.transparent,
            icon: LucideIcons.settings,
            title: 'Settings',
            trailing: _arrow,
            onTap: () => context.push('/settings'),
          ),
        ]),
        const SizedBox(height: 40),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _signOut(context),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.onSurface,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16)),
            child: const Text('Sign out'),
          ),
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await lakeConfirm(
      context,
      title: 'Sign out',
      text: 'Are you sure you want to sign out?',
      yes: 'Sign out',
    );
    if (confirmed && context.mounted) {
      context.read<AuthBloc>().add(const SignOutRequested());
    }
  }
}
