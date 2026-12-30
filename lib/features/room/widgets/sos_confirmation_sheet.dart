import 'dart:async';
import 'package:flutter/material.dart';
import 'call_emergency.dart';

class SosConfirmationSheet extends StatefulWidget {
  final VoidCallback onTrigger;

  const SosConfirmationSheet({super.key, required this.onTrigger});

  static Future<void> show(BuildContext context, {required VoidCallback onTrigger}) {
    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFC0392B),
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              'Sending SOS Alert...',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFFC0392B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Everyone on this trip will be alerted. This does not call emergency services.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: Color(0xFF2C3E50),
              ),
            ),
            const SizedBox(height: 24),
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 80,
                  height: 80,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return CircularProgressIndicator(
                        value: 1.0 - _controller.value,
                        strokeWidth: 8,
                        color: const Color(0xFFC0392B),
                        backgroundColor: Colors.grey.shade200,
                      );
                    },
                  ),
                ),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final secondsLeft = (3 - (_controller.value * 3)).ceil();
                    return Text(
                      '$secondsLeft',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFC0392B),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFC0392B),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _sendAndCall,
                icon: const Icon(Icons.call_rounded),
                label: const Text(
                  'Send now and call $emergencyNumber',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey.shade200,
                  foregroundColor: const Color(0xFF2C3E50),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                onPressed: _cancel,
                child: const Text(
                  'CANCEL',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
