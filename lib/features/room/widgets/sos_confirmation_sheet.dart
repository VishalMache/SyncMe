import 'dart:async';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';
import 'call_emergency.dart';

class SosConfirmationSheet extends StatefulWidget {
  final VoidCallback onTrigger;

  const SosConfirmationSheet({super.key, required this.onTrigger});

  static Future<void> show(BuildContext context, {required VoidCallback onTrigger}) {
    // The user must choose: the sheet does not close on a tap outside.
    return showLakeSheet(
      context,
      isDismissible: false,
      builder: (_) => SosConfirmationSheet(onTrigger: onTrigger),
    );
  }

  @override
  State<SosConfirmationSheet> createState() => _SosConfirmationSheetState();
}

class _SosConfirmationSheetState extends State<SosConfirmationSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isCancelled = false;

  @override
  void initState() {
    super.initState();
    // 3 seconds countdown
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    
    _controller.forward().then((_) {
      if (!_isCancelled && mounted) {
        widget.onTrigger();
        Navigator.pop(context); // Close sheet after trigger
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _cancel() {
    _isCancelled = true;
    _controller.stop();
    Navigator.pop(context);
  }

  /// The SOS goes out first, because the countdown stops behind the dialer.
  void _sendAndCall() {
    if (_isCancelled) return;
    _isCancelled = true;
    _controller.stop();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    widget.onTrigger();
    callEmergency(messenger);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Sending SOS Alert...', style: AppTextStyles.displayMedium),
        const SizedBox(height: 8),
        Text(
          'Everyone on this trip will be alerted. This does not call emergency services.',
          style:
              AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted),
        ),
        const SizedBox(height: 20),
        Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 88,
                  height: 88,
                  child: CircularProgressIndicator(
                    value: 1.0 - _controller.value,
                    strokeWidth: 7,
                    color: AppColors.error,
                    backgroundColor: AppColors.row,
                  ),
                ),
                Text(
                  '${(3 - (_controller.value * 3)).ceil()}',
                  style: AppTextStyles.displayLarge.copyWith(fontSize: 36),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          style: LakeButtons.danger,
          onPressed: _sendAndCall,
          icon: const Icon(LucideIcons.phone, size: 20),
          label: const Text('Send now and call $emergencyNumber'),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          style: LakeButtons.quiet,
          onPressed: _cancel,
          child: const Text('CANCEL'),
        ),
      ],
    );
  }
}
