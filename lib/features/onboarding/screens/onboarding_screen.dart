// lib/features/onboarding/screens/onboarding_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';
import '../../auth/screens/login_screen.dart' show TripMarker, TripScene;

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Picture, title, text.
  static const List<(Widget, String, String)> _slides = [
    (
      TripScene(markers: [
        TripMarker('Asha', 0.20, 0.26),
        TripMarker('Dev', 0.52, 0.40),
        TripMarker('You', 0.32, 0.68, you: true),
        TripMarker('Mira', 0.78, 0.60),
      ]),
      'See everyone on one live map.',
      'Everyone who shares their location shows up on the trip map.',
    ),
    (
      _ChatPicture(),
      'Chat and pins, right on the trip.',
      'Group chat and shared map pins keep the plan in one place.',
    ),
    (
      _SosPicture(),
      'One tap tells the group you need help.',
      'Tap SOS to alert everyone on your trip and show them where you are. It does not call emergency services.',
    ),
  ];

  void _goToLogin() async {
    await HiveService.markOnboardingComplete();
    if (mounted) context.go('/login');
  }

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _goToLogin();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _currentPage == _slides.length - 1;
    return LakePage(
      showBack: false,
      bottom: ElevatedButton(
        onPressed: _nextPage,
        style: last ? null : LakeButtons.dark,
        child: Text(last ? 'Get started' : 'Next'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                // One bar for each slide. Black up to the current slide.
                for (var i = 0; i < _slides.length; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: 3,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: i <= _currentPage
                            ? AppColors.onSurface
                            : AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: _goToLogin,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.onSurfaceMuted,
                      minimumSize: const Size(64, 48)),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (index) => setState(() => _currentPage = index),
              itemBuilder: (context, index) {
                final (picture, title, text) = _slides[index];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: LayoutBuilder(builder: (context, page) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The picture takes the room that the text leaves.
                      Expanded(
                        child: ExcludeSemantics(
                          child: Container(
                            width: double.infinity,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: AppColors.row,
                              borderRadius: BorderRadius.circular(28),
                            ),
                            child: picture,
                          ),
                        ),
                      ),
                      // With very large text the words scroll, not overflow.
                      ConstrainedBox(
                        constraints:
                            BoxConstraints(maxHeight: page.maxHeight * 0.62),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(top: 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: AppTextStyles.displayLarge.copyWith(
                                    fontSize: 36, height: 1.08, letterSpacing: -1, wordSpacing: 2),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                text,
                                style: AppTextStyles.bodyLarge
                                    .copyWith(color: AppColors.onSurfaceMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Two chat messages and a shared map pin, as they look in the app.
class _ChatPicture extends StatelessWidget {
  const _ChatPicture();

  Widget _bubble(String text, {bool mine = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? AppColors.onSurface : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
        ),
        child: Text(text,
            style: AppTextStyles.bodyLarge
                .copyWith(color: mine ? Colors.white : AppColors.onSurface)),
      );

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 290,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const LakeAvatar(id: 'Asha', name: 'Asha', size: 32),
                  const SizedBox(width: 8),
                  _bubble('Lunch at the viewpoint?'),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 40),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.person('Asha'),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(LucideIcons.mapPin,
                            size: 18, color: Colors.white),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Viewpoint',
                              style: AppTextStyles.headlineSmall
                                  .copyWith(fontSize: 15)),
                          Text('Pin by Asha · 400 m',
                              style: AppTextStyles.bodySmall),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: _bubble('On my way', mine: true),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const LakeAvatar(id: 'Dev', name: 'Dev', size: 32),
                  const SizedBox(width: 8),
                  _bubble('Save me a seat'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The SOS button during its countdown, with the call shortcut.
class _SosPicture extends StatelessWidget {
  const _SosPicture();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 184,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const SizedBox.square(
                      dimension: 184,
                      child: CircularProgressIndicator(
                        value: 0.6,
                        strokeWidth: 7,
                        strokeCap: StrokeCap.round,
                        color: AppColors.error,
                        backgroundColor: AppColors.border,
                      ),
                    ),
                    Container(
                      width: 148, height: 148,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                          color: AppColors.error, shape: BoxShape.circle),
                      child: Text('3',
                          style: AppTextStyles.displayLarge.copyWith(
                              fontSize: 72, height: 1, color: Colors.white)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text('Sending SOS to your group',
                  style: AppTextStyles.headlineSmall),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.phone,
                        size: 16, color: AppColors.onSurface),
                    const SizedBox(width: 8),
                    Text('Call 112', style: AppTextStyles.labelLarge),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
