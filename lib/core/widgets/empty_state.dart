import 'package:flutter/material.dart';
import 'lake.dart';

/// "Nothing here yet": icon, title, one line, and maybe one action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => LakeState(
        icon: icon,
        title: title,
        text: subtitle,
        action: onAction == null ? null : actionLabel,
        onAction: onAction,
      );
}
