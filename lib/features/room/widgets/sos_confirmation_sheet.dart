import 'dart:async';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  int _secondsLeft = 3;

  @override
  void initState() {
    super.initState();
    // 3 seconds countdown
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    // One strong tick per second, so the countdown is felt in a pocket too.
    HapticFeedback.heavyImpact().ignore();
    _controller.addListener(() {
      final left = (3 - _controller.value * 3).ceil();
      if (left == _secondsLeft) return;
      _secondsLeft = left;
      if (left > 0) HapticFeedback.heavyImpact().ignore();
    });

    _controller.forward().then((_) {
      if (!_isCancelled && mounted) {
        _isCancelled = true;
        HapticFeedback.vibrate().ignore();
        // Close first: the trigger may open a sheet of its own.
        Navigator.pop(context);
        widget.onTrigger();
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
    HapticFeedback.vibrate().ignore();
    widget.onTrigger();
    callEmergency(messenger);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Sending SOS in', style: AppTextStyles.displayMedium),
        const SizedBox(height: 20),
        Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 148,
                  height: 148,
                  child: CircularProgressIndicator(
                    value: 1.0 - _controller.value,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    color: AppColors.error,
                    backgroundColor: AppColors.row,
                  ),
                ),
                Text(
                  '${(3 - (_controller.value * 3)).ceil()}',
                  style: AppTextStyles.displayLarge.copyWith(
                      fontSize: 72,
                      height: 1,
                      letterSpacing: -2,
                      color: AppColors.error),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Everyone on this trip will be alerted. This does not call emergency services.',
          style:
              AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          style: LakeButtons.danger,
          onPressed: _sendAndCall,
          icon: const Icon(LucideIcons.phone, size: 20),
          label: const Text('Send now and call $emergencyNumber'),
        ),
        const SizedBox(height: 8),
        // As large as the red button: stopping must be as easy as sending.
        ElevatedButton(
          style: LakeButtons.quiet.copyWith(
              minimumSize:
                  const WidgetStatePropertyAll(Size.fromHeight(56))),
          onPressed: _cancel,
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
