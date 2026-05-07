import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_sizes.dart';
import '../constants/app_text_styles.dart';

/// Reusable card components matching the UI Design System specs.

/// CRD-001: Standard White Card
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSizes.spacingM),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.borderM,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 2,
            offset: const Offset(0, 0),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.borderM,
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// CRD-002: Hero Banner Card
class AppHeroCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget>? chips;

  const AppHeroCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.chips,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSizes.spacingXL),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: AppRadii.borderL,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.displayMedium.copyWith(color: Colors.white),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSizes.spacingXS),
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.white),
                  ),
                ],
                if (chips != null && chips!.isNotEmpty) ...[
                  const SizedBox(height: AppSizes.spacingM),
                  Wrap(
                    spacing: AppSizes.spacingS,
                    runSpacing: AppSizes.spacingS,
                    children: chips!,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSizes.spacingM),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// CRD-003: Stat Card
class AppStatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData? icon;
  final bool isErrorTinted;

  const AppStatCard({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.isErrorTinted = false,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = isErrorTinted ? AppColors.error : AppColors.primary;

    return Container(
      width: 80,
      padding: const EdgeInsets.all(AppSizes.spacingS),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadii.borderM,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 2,
            offset: const Offset(0, 0),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: primaryColor, size: AppSizes.iconMD),
            const SizedBox(height: AppSizes.spacingXXS),
          ],
          Text(
            value,
            style: AppTextStyles.headlineMedium.copyWith(color: primaryColor),
            textAlign: TextAlign.center,
          ),
          Text(
            label,
            style: AppTextStyles.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
