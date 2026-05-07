// lib/features/settings/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/hive_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _locationGranted = false;
  bool _notificationGranted = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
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
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Settings'),
          backgroundColor: AppColors.secondary,
          foregroundColor: AppColors.surface,
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ── Permissions section ─────────────────────────────────────────
            _SectionHeader(title: 'PERMISSIONS'),
            const SizedBox(height: 8),
            _SettingsCard(
              children: [
                _PermissionTile(
                  icon: Icons.location_on_rounded,
                  title: 'Location',
                  subtitle: _locationGranted ? 'Granted' : 'Not granted',
                  isGranted: _locationGranted,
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
                const Divider(height: 1),
                _PermissionTile(
                  icon: Icons.notifications_rounded,
                  title: 'Notifications',
                  subtitle: _notificationGranted ? 'Granted' : 'Not granted',
                  isGranted: _notificationGranted,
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
              ],
            ),

            const SizedBox(height: 24),

            // ── Account section ─────────────────────────────────────────────
            _SectionHeader(title: 'ACCOUNT'),
            const SizedBox(height: 8),
            _SettingsCard(
              children: [
                _SettingsTile(
                  icon: Icons.person_rounded,
                  title: 'Edit Profile',
                  subtitle: 'Change name, phone, or bio',
                  onTap: () => context.push('/profile-setup'),
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.delete_outline_rounded,
                  title: 'Clear Local Cache',
                  subtitle: 'Remove offline data (chat queue, location cache)',
                  iconColor: AppColors.warning,
                  onTap: () => _confirmClearCache(context),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ── About section ───────────────────────────────────────────────
            _SectionHeader(title: 'ABOUT'),
            const SizedBox(height: 8),
            _SettingsCard(
              children: [
                _SettingsTile(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy Policy',
                  onTap: () => _launchUrl('https://syncup.app/privacy'),
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.description_outlined,
                  title: 'Terms of Service',
                  onTap: () => _launchUrl('https://syncup.app/terms'),
                ),
                const Divider(height: 1),
                _SettingsTile(
                  icon: Icons.info_outline_rounded,
                  title: 'App Version',
                  subtitle: '1.0.0',
                  trailing: const SizedBox.shrink(),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // ── Sign out ────────────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () => _signOut(context),
                icon: const Icon(Icons.logout_rounded, color: AppColors.error),
                label: const Text(
                  'Sign Out',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── Footer ──────────────────────────────────────────────────────
            const Center(
              child: Text(
                'Made with ❤️ for trekkers',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.onSurfaceMuted,
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  void _showPermissionDialog(BuildContext context, String name) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('$name Permission Required',
            style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
        content: Text(
          'SyncUp needs $name permission to work properly. '
          'Please enable it in your device settings.',
          style: const TextStyle(fontFamily: 'Poppins'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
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
        title: const Text('Clear Cache',
            style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
        content: const Text(
          'This will remove all offline data including queued chat messages '
          'and cached locations. This action cannot be undone.',
          style: TextStyle(fontFamily: 'Poppins'),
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
      await HiveService.locationCache.clear();
      await HiveService.chatQueue.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cache cleared successfully')),
        );
      }
    }
  }

  Future<void> _signOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out',
            style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
        content: const Text(
          'Are you sure you want to sign out?',
          style: TextStyle(fontFamily: 'Poppins'),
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
      await HiveService.appPrefs.clear();
      await HiveService.locationCache.clear();
      if (mounted) {
        context.read<AuthBloc>().add(const SignOutRequested());
      }
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

// ── Building blocks ─────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.onSurfaceMuted,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color iconColor;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.iconColor = AppColors.accent,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withAlpha(20),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(title,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.secondary,
          )),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: AppColors.onSurfaceMuted,
              ))
          : null,
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.onSurfaceMuted),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isGranted;
  final VoidCallback onTap;

  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isGranted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (isGranted ? AppColors.success : AppColors.warning).withAlpha(20),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon,
            color: isGranted ? AppColors.success : AppColors.warning, size: 22),
      ),
      title: Text(title,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.secondary,
          )),
      subtitle: Text(subtitle,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            color: isGranted ? AppColors.success : AppColors.warning,
          )),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: (isGranted ? AppColors.success : AppColors.warning).withAlpha(20),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          isGranted ? 'ON' : 'OFF',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isGranted ? AppColors.success : AppColors.warning,
          ),
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}
