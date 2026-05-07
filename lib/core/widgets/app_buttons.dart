import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_sizes.dart';
import '../constants/app_text_styles.dart';

/// Reusable button components matching the UI Design System specs.

enum AppButtonType { primary, secondary, text, danger }

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonType type;
  final IconData? icon;
  final bool isLoading;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.type = AppButtonType.primary,
    this.icon,
    this.isLoading = false,
  });

  /// BTN-001: Primary CTA
  const AppButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.primary;

  /// BTN-002: Secondary Outlined
  const AppButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.secondary;

  /// BTN-003: Text / Ghost
  const AppButton.text({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.text;

  /// BTN-004: Danger CTA
  const AppButton.danger({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.danger;

  @override
  Widget build(BuildContext context) {
    if (type == AppButtonType.text) {
      return TextButton(
        onPressed: isLoading ? null : onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSizes.buttonHeightSM),
          foregroundColor: AppColors.primary,
          textStyle: AppTextStyles.labelMedium,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.borderM, // Ghost uses default shape
          ),
        ),
        child: _buildChild(),
      );
    }

    if (type == AppButtonType.secondary) {
      return OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
          foregroundColor: AppColors.secondary,
          side: const BorderSide(color: AppColors.secondary, width: 1.5),
          textStyle: AppTextStyles.labelLarge,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadii.borderXL,
          ),
        ),
        child: _buildChild(),
      );
    }

    // Primary or Danger
    final bgColor = type == AppButtonType.danger ? AppColors.error : AppColors.primary;
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
        backgroundColor: bgColor,
        foregroundColor: Colors.white,
        textStyle: AppTextStyles.labelLarge,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.borderXL,
        ),
        disabledBackgroundColor: bgColor.withOpacity(0.4),
      ),
      child: _buildChild(),
    );
  }

  Widget _buildChild() {
    if (isLoading) {
      return SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(
            type == AppButtonType.primary || type == AppButtonType.danger
                ? Colors.white
                : AppColors.primary,
          ),
        ),
      );
    }

    final textWidget = Text(
      type == AppButtonType.text ? label : label.toUpperCase(),
      textAlign: TextAlign.center,
    );

    if (icon != null) {
      // BTN-005 Icon + Text
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 24),
          const SizedBox(width: AppSizes.spacingXS), // 8dp gap
          Flexible(child: textWidget),
        ],
      );
    }

    return textWidget;
  }
}

/// BTN-006: Circular FAB — SOS
class SosFab extends StatelessWidget {
  final VoidCallback onPressed;
  final bool isActive;

  const SosFab({super.key, required this.onPressed, this.isActive = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.sosFabSize,
      height: AppSizes.sosFabSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.sosActive,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: const Center(
            child: Text(
              'SOS',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// FAB for Map Actions (BTN-007, BTN-008)
class MapActionFab extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color backgroundColor;
  final int? badgeCount;

  const MapActionFab({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.backgroundColor,
    this.badgeCount,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSizes.fabSize,
      height: AppSizes.fabSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          FloatingActionButton(
            heroTag: null, // prevent tag conflicts
            onPressed: onPressed,
            backgroundColor: backgroundColor,
            elevation: 4, // elevationHigh equivalent
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          if (badgeCount != null && badgeCount! > 0)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: AppColors.error,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  badgeCount! > 99 ? '99+' : badgeCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
