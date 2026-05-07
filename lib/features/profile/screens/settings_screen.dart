import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';
import '../../../core/widgets/app_cards.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _sosAlerts = true;
  bool _roomEvents = true;
  bool _chatMessages = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Settings', style: AppTextStyles.headlineMedium.copyWith(color: Colors.white)),
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSizes.spacingL),
        children: [
          _SectionLabel('NOTIFICATIONS'),
          _ToggleRow(
            title: 'SOS Alerts',
            subtitle: 'Emergency alerts from trek members',
            value: _sosAlerts,
            onChanged: (val) => setState(() => _sosAlerts = val),
          ),
          const SizedBox(height: AppSizes.spacingS),
          _ToggleRow(
            title: 'Room Events',
            subtitle: 'Updates on basecamp and stays',
            value: _roomEvents,
            onChanged: (val) => setState(() => _roomEvents = val),
          ),
          const SizedBox(height: AppSizes.spacingS),
          _ToggleRow(
            title: 'Chat Messages',
            subtitle: 'Direct and group trek messages',
            value: _chatMessages,
            onChanged: (val) => setState(() => _chatMessages = val),
          ),
          
          const SizedBox(height: AppSizes.spacingXXL),
          _SectionLabel('LOCATION SERVICES'),
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.pin_drop_rounded, color: AppColors.primary, size: AppSizes.iconMD),
                const SizedBox(width: AppSizes.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Permissions Status', style: AppTextStyles.labelLarge),
                      Text('Always Allowed', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.success)),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    // TODO: Open device settings
                  },
                  child: Text('Change', style: AppTextStyles.labelMedium.copyWith(color: AppColors.accent)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSizes.spacingS),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.onSurfaceMuted, size: AppSizes.iconSM),
                const SizedBox(width: AppSizes.spacingXS),
                Expanded(
                  child: Text(
                    'Background Usage: SyncUp requires continuous location access to keep your group informed of your whereabouts during an active trek, even when the app is minimized.',
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSizes.spacingXXL),
          _SectionLabel('MAP PREVIEW MODE'),
          AppCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: AppRadii.borderM,
              child: Container(
                height: 120,
                color: AppColors.border,
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.map_rounded, color: AppColors.onSurfaceMuted, size: AppSizes.iconLG),
                    const SizedBox(height: AppSizes.spacingXS),
                    Text('Map Style: Terrain', style: AppTextStyles.labelMedium.copyWith(color: AppColors.onSurfaceMuted)),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: AppSizes.spacingXXL),
          _SectionLabel('APP INFO'),
          _ActionRow(title: 'Privacy Policy', onTap: () {}),
          const SizedBox(height: AppSizes.spacingS),
          _ActionRow(title: 'Terms of Service', onTap: () {}),
          const SizedBox(height: AppSizes.spacingS),
          _ActionRow(title: 'Help & Support', onTap: () {}),

          const SizedBox(height: AppSizes.spacingXXL),
          Center(
            child: Text(
              'SyncUp v1.0.0 (Build 100)\nMade for explorers',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSizes.spacingXXL),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spacingS),
      child: Text(
        label,
        style: AppTextStyles.labelMedium.copyWith(
          color: AppColors.accent,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingM, vertical: AppSizes.spacingXS),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.labelLarge),
                Text(subtitle, style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _ActionRow({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingM, vertical: AppSizes.spacingM),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: AppTextStyles.labelLarge),
          const Icon(Icons.chevron_right_rounded, color: AppColors.onSurfaceMuted),
        ],
      ),
    );
  }
}
