import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../bloc/auth_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  static const _people = [
    TripMarker('Asha', 0.18, 0.30),
    TripMarker('Dev', 0.50, 0.42),
    TripMarker('You', 0.28, 0.68, you: true),
    TripMarker('Mira', 0.68, 0.76),
    TripMarker('Zoya', 0.84, 0.36),
  ];

  @override
  Widget build(BuildContext context) {
    final muted = TextButton.styleFrom(
      foregroundColor: AppColors.onSurfaceMuted,
      textStyle: AppTextStyles.bodySmall,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          context.go('/home');
        } else if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.error,
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(builder: (context, page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: LakeBrand(),
                ),
              ),
              // The picture takes the room that the text below leaves.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ExcludeSemantics(
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.row,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: const TripScene(markers: _people),
                    ),
                  ),
                ),
              ),
              // With very large text this part scrolls instead of overflowing.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: page.maxHeight * 0.68),
                child: SingleChildScrollView(
                child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Know where your\ngroup is.',
                      style: AppTextStyles.displayLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'One live map for the whole trip, with chat, pins and SOS.',
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: AppColors.onSurfaceMuted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    BlocBuilder<AuthBloc, AuthState>(
                      builder: (context, state) {
                        final isLoading = state is AuthLoading;
                        return ElevatedButton(
                          onPressed: isLoading
                              ? null
                              : () => context.read<AuthBloc>().add(
                                  const GoogleSignInRequested(),
                                ),
                          style: LakeButtons.dark,
                          child: isLoading
                              ? const SizedBox.square(
                                  dimension: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(
                                      'assets/images/google_logo.png',
                                      width: 22,
                                      height: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    const Text('Continue with Google'),
                                  ],
                                ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 16,
                      children: [
                        TextButton(
                          style: muted,
                          onPressed: () => context.push('/terms'),
                          child: const Text('Terms of Service'),
                        ),
                        TextButton(
                          style: muted,
                          onPressed: () => context.push('/privacy'),
                          child: const Text('Privacy Policy'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ),
              ),
            ],
          )),
        ),
      ),
    );
  }
}

/// One member in a [TripScene]. [x] and [y] go from 0 to 1 inside the scene.
class TripMarker {
  final String name;
  final double x;
  final double y;
  final bool you;
  const TripMarker(this.name, this.x, this.y, {this.you = false});
}

/// A small picture of the live map: member markers on a faint grid, joined by
/// the coral route of the logo. Used on the sign-in page and in the first-run slides.
class TripScene extends StatelessWidget {
  final List<TripMarker> markers;
  const TripScene({super.key, required this.markers});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _ScenePainter(markers)),
            ),
            for (final m in markers)
              Positioned(
                left: m.x * size.width - 40,
                top: m.y * size.height - 22,
                width: 80,
                child: Column(
                  children: [
                    if (m.you)
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.signal,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.background,
                            width: 2.5,
                          ),
                        ),
                        child: const Icon(
                          LucideIcons.navigation,
                          size: 20,
                          color: AppColors.onSurface,
                        ),
                      )
                    else
                      LakeAvatar(
                        id: m.name,
                        name: m.name,
                        size: 44,
                        ring: AppColors.background,
                      ),
                    const SizedBox(height: 3),
                    // The name sits on a small tag, as on the real map.
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        m.name,
                        maxLines: 1,
                        style: AppTextStyles.labelMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ScenePainter extends CustomPainter {
  final List<TripMarker> markers;
  const _ScenePainter(this.markers);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.onSurface.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var x = 20.0; x < size.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 20.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final route = Path();
    for (final (i, m) in markers.indexed) {
      final p = Offset(m.x * size.width, m.y * size.height);
      i == 0 ? route.moveTo(p.dx, p.dy) : route.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      route,
      Paint()
        ..color = AppColors.signal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.markers != markers;
}
