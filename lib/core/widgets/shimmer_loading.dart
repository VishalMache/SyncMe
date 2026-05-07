import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_colors.dart';

/// Reusable shimmer loading placeholder (SYS-002).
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
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: child,
    );
  }

  // ── Pre-built patterns ──────────────────────────────────────────────────

  /// List shimmer — used for Home (groups list), Members, Rooms list.
  static Widget list({int itemCount = 4}) {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                borderRadius: BorderRadius.circular(16),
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
                borderRadius: BorderRadius.circular(16),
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

/// Reusable empty state (SYS-003) with icon, title, subtitle, and optional CTA.
class EmptyStateWidget extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 56, color: AppColors.primary.withAlpha(120)),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppColors.onSurfaceMuted,
                height: 1.6,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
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
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.error.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Something went wrong',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.onSurfaceMuted,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: const Text('Retry'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
        borderRadius: BorderRadius.circular(8),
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
