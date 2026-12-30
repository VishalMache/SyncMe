import 'package:flutter/material.dart';
import 'lake.dart';

/// White rounded card. Same look as [LakeCard].
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) =>
      LakeCard(padding: padding, onTap: onTap, child: child);
}
