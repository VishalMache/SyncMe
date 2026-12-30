import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'lake.dart';

enum AppButtonType { primary, secondary, text, danger }

/// A full width pill button. The app theme gives it the Lake look.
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

  /// Coral pill with dark text: the main action.
  const AppButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.primary;

  /// White pill: the second action.
  const AppButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.secondary;

  /// Text only.
  const AppButton.text({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.text;

  /// Red pill: only for actions that delete.
  const AppButton.danger({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  }) : type = AppButtonType.danger;

  @override
  Widget build(BuildContext context) {
    final onTap = isLoading ? null : onPressed;
    final child = isLoading
        ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: AppColors.onSurfaceMuted),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
              Flexible(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          );
    return switch (type) {
      AppButtonType.text => TextButton(onPressed: onTap, child: child),
      AppButtonType.secondary => OutlinedButton(onPressed: onTap, child: child),
      AppButtonType.danger => ElevatedButton(
          onPressed: onTap, style: LakeButtons.danger, child: child),
      AppButtonType.primary => ElevatedButton(onPressed: onTap, child: child),
    };
  }
}
