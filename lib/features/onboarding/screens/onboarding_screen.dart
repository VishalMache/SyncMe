// lib/features/onboarding/screens/onboarding_screen.dart
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Picture, title, text.
  static const _slides = [
    (
      'assets/illustrations/7.webp',
      'Discover & Track',
      'See everyone who shares their location on one live map. No more "where are you?"',
    ),
    (
      'assets/illustrations/8.webp',
      'Community Synced',
      'Group chat, shared pins, and instant coordination. Everything your group needs, in one trip.',
    ),
    (
      'assets/illustrations/6.webp',
      'One-Tap SOS',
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
      bottom: ElevatedButton.icon(
        onPressed: _nextPage,
        icon: const Icon(LucideIcons.arrowUpRight, size: 20),
        label: Text(last ? 'Get Started' : 'Next'),
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          const LakeBrand(),
          TextButton(onPressed: _goToLogin, child: const Text('Skip')),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (index) => setState(() => _currentPage = index),
              itemBuilder: (context, index) {
                final (image, title, text) = _slides[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      // The picture takes the room that the text leaves.
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(30),
                          child: Image.asset(image,
                              fit: BoxFit.cover, width: double.infinity),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(title,
                          style: AppTextStyles.displayLarge,
                          textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      Text(
                        text,
                        style: AppTextStyles.bodyLarge
                            .copyWith(color: AppColors.onSurfaceMuted),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          // Dots: the long one is the current slide.
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _currentPage == i ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _currentPage == i
                        ? AppColors.onSurface
                        : AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
