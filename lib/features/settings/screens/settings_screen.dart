// lib/features/settings/screens/settings_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../profile/bloc/profile_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/widgets/lake.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _locationGranted = false;
  bool _notificationGranted = false;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = 'SyncMe ${info.version} (${info.buildNumber})');
      }
    });
  }

  Future<void> _checkPermissions() async {
    final locationStatus = await Permission.location.status;
    final notificationStatus = await Permission.notification.status;
    if (mounted) {
      setState(() {
        _locationGranted = locationStatus.isGranted;
        _notificationGranted = notificationStatus.isGranted;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthUnauthenticated) {
          context.go('/login');
        } else if (state is AuthAuthenticated && state.problem != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.problem!)));
        }
      },
      child: LakePage(
        title: 'Settings',
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _buildProfileHeader(context),
            const SizedBox(height: 24),
            const LakeLabel('Device permissions'),
            LakeRow(
              icon: LucideIcons.mapPin,
              title: 'Location Services',
              subtitle: 'Needed to share your trip',
              trailing: _onOff(_locationGranted),
              onTap: () async {
                if (!_locationGranted) {
                  final status = await Permission.location.request();
                  setState(() => _locationGranted = status.isGranted);
                  if (!status.isGranted && mounted) {
                    _showPermissionDialog(context, 'Location');
                  }
                } else {
                  openAppSettings();
                }
              },
            ),
            const SizedBox(height: 8),
            LakeRow(
              icon: LucideIcons.bell,
              title: 'Push Notifications',
              subtitle: 'Alerts & group invites',
              trailing: _onOff(_notificationGranted),
              onTap: () async {
                if (!_notificationGranted) {
                  final status = await Permission.notification.request();
                  setState(() => _notificationGranted = status.isGranted);
                  if (!status.isGranted && mounted) {
                    _showPermissionDialog(context, 'Notifications');
                  }
                } else {
                  openAppSettings();
                }
              },
            ),
            const SizedBox(height: 24),
            const LakeLabel('Data & storage'),
            LakeRow(
              icon: LucideIcons.trash2,
              title: 'Delete Unsent Messages',
              subtitle: 'Chat messages still waiting on this phone',
              trailing: _arrow,
              onTap: () => _confirmClearCache(context),
            ),
            const SizedBox(height: 24),
            const LakeLabel('Support & legal'),
            LakeRow(
              icon: LucideIcons.shieldCheck,
              title: 'Privacy Policy',
              trailing: _arrow,
              onTap: () => context.push('/privacy'),
            ),
            const SizedBox(height: 8),
            LakeRow(
              icon: LucideIcons.fileText,
              title: 'Terms of Service',
              trailing: _arrow,
              onTap: () => context.push('/terms'),
            ),
            const SizedBox(height: 8),
            LakeRow(
              icon: LucideIcons.info,
              title: 'App Version',
              subtitle: _version,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => _signOut(context),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.onSurface,
                      minimumSize: const Size(48, 48)),
                  icon: const Icon(LucideIcons.logOut, size: 20),
                  label: const Text('Sign Out'),
                ),
                TextButton(
                  onPressed: _deleteAccount,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                      minimumSize: const Size(48, 48)),
                  child: const Text('Delete account'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const _arrow = Icon(LucideIcons.chevronRight,
      color: AppColors.onSurfaceMuted, size: 20);

  Widget _onOff(bool granted) =>
      granted ? const LakePill('ON') : const LakePill.muted('OFF');

  Widget _buildProfileHeader(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        String name = 'Explorer';
        String phone = '';
        String? avatarUrl;
        String? userId;

        if (state is ProfileLoaded) {
          name = state.user.displayName;
          phone = state.user.phone ?? 'Add your phone number';
          avatarUrl = state.user.avatarUrl;
          userId = state.user.id;
        }

        return LakeRow(
          leading: LakeAvatar(url: avatarUrl, id: userId, size: 48),
          title: name,
          subtitle: phone.isEmpty ? null : phone,
          trailing: const Icon(LucideIcons.pencil,
              color: AppColors.onSurfaceMuted, size: 20),
          onTap: () => context.push('/profile-setup'),
        );
      },
    );
  }

  void _showPermissionDialog(BuildContext context, String name) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('$name Permission Required'),
        content: Text(
          'SyncMe needs $name permission to work properly. '
          'Please enable it in your device settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearCache(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete unsent messages'),
        content: const Text(
          'Messages that were not sent yet are deleted and never reach your '
          'group. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await HiveService.chatQueue.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsent messages deleted')),
        );
      }
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'Your profile, routes, positions, and messages are deleted for good. '
          'Groups you own pass to another member, or are deleted if you are '
          'the only one. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<AuthBloc>().add(const AccountDeleteRequested());
    }
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text(
          'Are you sure you want to sign out?',
        ),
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

    if (confirmed == true && mounted) {
      this.context.read<AuthBloc>().add(const SignOutRequested());
    }
  }

}
