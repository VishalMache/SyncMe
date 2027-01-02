// lib/features/settings/screens/settings_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/widgets/lake.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  // True from the confirmed tap on Delete account until the server answers.
  bool _deleting = false;
  bool _locationGranted = false;
  bool _notificationGranted = false;
  String _version = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = 'SyncMe ${info.version} (${info.buildNumber})');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The user may have changed a permission in the system settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermissions();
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
          setState(() => _deleting = false);
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.problem!)));
        }
      },
      child: LakePage(
        title: 'Settings',
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const LakeLabel('Permissions'),
            LakeBlock(rows: [
              LakeRow(
                color: Colors.transparent,
                icon: LucideIcons.mapPin,
                title: 'Location',
                subtitle: 'Needed to share your trip',
                trailing: _state(_locationGranted),
                onTap: () async {
                  if (!_locationGranted) {
                    final status = await Permission.location.request();
                    if (!context.mounted) return;
                    setState(() => _locationGranted = status.isGranted);
                    if (!status.isGranted) {
                      _showPermissionDialog(context, 'Location');
                    }
                  } else {
                    openAppSettings();
                  }
                },
              ),
              LakeRow(
                color: Colors.transparent,
                icon: LucideIcons.bell,
                title: 'Notifications',
                subtitle: 'SOS alerts and invites',
                trailing: _state(_notificationGranted),
                onTap: () async {
                  if (!_notificationGranted) {
                    final status = await Permission.notification.request();
                    if (!context.mounted) return;
                    setState(() => _notificationGranted = status.isGranted);
                    if (!status.isGranted) {
                      _showPermissionDialog(context, 'Notifications');
                    }
                  } else {
                    openAppSettings();
                  }
                },
              ),
            ]),
            const SizedBox(height: 28),
            const LakeLabel('Data'),
            LakeBlock(rows: [
              LakeRow(
                color: Colors.transparent,
                icon: LucideIcons.trash2,
                title: 'Delete unsent messages',
                subtitle: 'Chat messages still waiting on this phone',
                trailing: _arrow,
                onTap: () => _confirmClearCache(context),
              ),
            ]),
            const SizedBox(height: 28),
            const LakeLabel('About'),
            LakeBlock(rows: [
              LakeRow(
                color: Colors.transparent,
                icon: LucideIcons.shieldCheck,
                title: 'Privacy Policy',
                trailing: _arrow,
                onTap: () => context.push('/privacy'),
              ),
              LakeRow(
                color: Colors.transparent,
                icon: LucideIcons.fileText,
                title: 'Terms of Service',
                trailing: _arrow,
                onTap: () => context.push('/terms'),
              ),
            ]),
            const SizedBox(height: 28),
            LakeBlock(rows: [
              LakeRow(
                color: Colors.transparent,
                icon: LucideIcons.logOut,
                title: 'Sign out',
                onTap: () => _signOut(context),
              ),
            ]),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _deleting ? null : _deleteAccount,
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16)),
                child: _deleting
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.error)),
                          SizedBox(width: 10),
                          Text('Deleting account...'),
                        ],
                      )
                    : const Text('Delete account'),
              ),
            ),
            if (_version.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(_version, style: AppTextStyles.bodySmall),
              ),
          ],
        ),
      ),
    );
  }

  static const _arrow = Icon(LucideIcons.chevronRight,
      color: AppColors.onSurfaceMuted, size: 20);

  Widget _state(bool granted) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(granted ? 'Allowed' : 'Off',
              style: AppTextStyles.bodyMedium.copyWith(
                  color: granted
                      ? AppColors.onSurface
                      : AppColors.onSurfaceMuted)),
          const SizedBox(width: 4),
          _arrow,
        ],
      );

  Future<void> _showPermissionDialog(BuildContext context, String name) async {
    final open = await lakeConfirm(
      context,
      title: '$name permission required',
      text: 'SyncMe needs $name permission to work properly. '
          'Please enable it in your device settings.',
      yes: 'Open settings',
    );
    if (open) openAppSettings();
  }

  Future<void> _confirmClearCache(BuildContext context) async {
    final confirmed = await lakeConfirm(
      context,
      title: 'Delete unsent messages',
      text: 'Messages that were not sent yet are deleted and never reach your '
          'group. This cannot be undone.',
      yes: 'Delete messages',
      danger: true,
    );

    if (confirmed && mounted) {
      await HiveService.chatQueue.clear();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unsent messages deleted')),
        );
      }
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await lakeConfirm(
      context,
      title: 'Delete account?',
      text:
          'Your profile, routes, positions, and messages are deleted for good. '
          'Groups you own pass to another member, or are deleted if you are '
          'the only one. This cannot be undone.',
      yes: 'Delete account',
      danger: true,
    );
    if (confirmed && mounted) {
      setState(() => _deleting = true);
      context.read<AuthBloc>().add(const AccountDeleteRequested());
    }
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

/// Rows in one grey block with a thin line between them.
class LakeBlock extends StatelessWidget {
  final List<Widget> rows;
  const LakeBlock({super.key, required this.rows});

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.row,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0)
                const Divider(
                    height: 1, thickness: 1, indent: 54, color: AppColors.border),
              row,
            ],
          ],
        ),
      );
}
