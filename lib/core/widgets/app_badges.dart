import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_sizes.dart';
import '../constants/app_text_styles.dart';

/// Reusable badges matching UI Design System specs.

/// BDG-001: Role Badge
class AppRoleBadge extends StatelessWidget {
  final String role; // 'OWNER', 'MEMBER', 'LEAD'

  const AppRoleBadge({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;

    switch (role.toUpperCase()) {
      case 'OWNER':
        bgColor = AppColors.primary.withOpacity(0.15);
        textColor = AppColors.primary;
        break;
      case 'LEAD':
        bgColor = AppColors.success.withOpacity(0.15);
        textColor = AppColors.success;
        break;
      default: // MEMBER
        bgColor = AppColors.accent.withOpacity(0.15);
        textColor = AppColors.accent;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.borderXS,
      ),
      child: Text(
        role.toUpperCase(),
        style: AppTextStyles.labelMedium.copyWith(
          color: textColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// BDG-002: Room Status Badge
class AppStatusBadge extends StatelessWidget {
  final String status; // 'PENDING', 'ACTIVE', 'ENDED'

  const AppStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;
    bool showDot = false;

    switch (status.toUpperCase()) {
      case 'ACTIVE':
      case 'LIVE':
        bgColor = AppColors.error;
        textColor = Colors.white;
        showDot = true;
        break;
      case 'PENDING':
        bgColor = AppColors.warning;
        textColor = AppColors.onSurface;
        break;
      default: // ENDED
        bgColor = AppColors.surfaceVariant;
        textColor = AppColors.onSurfaceMuted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadii.borderXS,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSizes.spacingXS),
          ],
          Text(
            status.toUpperCase(),
            style: AppTextStyles.labelMedium.copyWith(
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
