import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_colors.dart';
import 'lake.dart';

/// Grey moving shapes that show while a screen loads.
///
/// Provides pre-built patterns for common screen layouts:
/// - [ShimmerLoading.list] — vertical list of cards (Home, Members, Rooms)
/// - [ShimmerLoading.card] — single header card (Group Dashboard, Profile)
/// - [ShimmerLoading.chat] — chat bubble pattern
class ShimmerLoading extends StatelessWidget {
  final Widget child;

  const ShimmerLoading({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.border,
      highlightColor: AppColors.surfaceVariant,
      child: child,
    );
  }

  // ── Pre-built patterns ──────────────────────────────────────────────────

  /// List shimmer — used for Home (groups list), Members, Rooms list.
  static Widget list({int itemCount = 4}) {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: List.generate(itemCount, (index) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                const _ShimmerCircle(radius: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ShimmerBox(width: 140 + (index % 3) * 30, height: 14),
                      const SizedBox(height: 8),
                      _ShimmerBox(width: 200 + (index % 2) * 40, height: 10),
                    ],
                  ),
                ),
              ],
            ),
          )),
        ),
      ),
    );
  }

  /// Card + list combo — used for Group Dashboard.
  static Widget cardWithList() {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Row(
                children: [
                  const _ShimmerCircle(radius: 36),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        _ShimmerBox(width: 160, height: 16),
                        SizedBox(height: 8),
                        _ShimmerBox(width: 120, height: 12),
                        SizedBox(height: 8),
                        _ShimmerBox(width: 100, height: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Action buttons
            Row(
              children: [
                Expanded(child: _ShimmerBox(width: double.infinity, height: 72)),
                const SizedBox(width: 12),
                Expanded(child: _ShimmerBox(width: double.infinity, height: 72)),
              ],
            ),
            const SizedBox(height: 24),
            const _ShimmerBox(width: 60, height: 10),
            const SizedBox(height: 12),
            ...List.generate(3, (_) => const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: _ShimmerBox(width: double.infinity, height: 56),
            )),
          ],
        ),
      ),
    );
  }

  /// Profile shimmer — avatar + info card.
  static Widget profile() {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 32),
            const _ShimmerCircle(radius: 52),
            const SizedBox(height: 16),
            const _ShimmerBox(width: 160, height: 18),
            const SizedBox(height: 8),
            const _ShimmerBox(width: 200, height: 12),
            const SizedBox(height: 32),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Column(
                children: const [
                  _ShimmerBox(width: double.infinity, height: 14),
                  SizedBox(height: 16),
                  _ShimmerBox(width: double.infinity, height: 14),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chat shimmer — alternating message bubbles.
  static Widget chat() {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          children: [
            // Incoming message (left)
            _chatBubble(isRight: false, width: 220),
            const SizedBox(height: 12),
            // Outgoing message (right)
            _chatBubble(isRight: true, width: 180),
            const SizedBox(height: 12),
            _chatBubble(isRight: false, width: 260),
            const SizedBox(height: 12),
            _chatBubble(isRight: true, width: 200),
            const SizedBox(height: 12),
            _chatBubble(isRight: false, width: 160),
          ],
        ),
      ),
    );
  }

  static Widget _chatBubble({required bool isRight, required double width}) {
    return Row(
      mainAxisAlignment: isRight ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (!isRight) ...[
          const _ShimmerCircle(radius: 16),
          const SizedBox(width: 8),
        ],
        _ShimmerBox(width: width, height: 40),
      ],
    );
  }
}

/// Reusable error state with retry button.
class ErrorStateWidget extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorStateWidget({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) => LakeState(
        icon: LucideIcons.cloudOff,
        title: 'Something went wrong',
        text: message,
        action: 'Retry',
        onAction: onRetry,
      );
}

// ── Building blocks ───────────────────────────────────────────────────────────

class _ShimmerBox extends StatelessWidget {
  final double width;
  final double height;

  const _ShimmerBox({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}

class _ShimmerCircle extends StatelessWidget {
  final double radius;
  const _ShimmerCircle({required this.radius});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
    );
  }
}
