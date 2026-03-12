import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/hive_service.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingSlide> _slides = const [
    _OnboardingSlide(
      icon: Icons.map_rounded,
      color: Color(0xFFFF8A65),
      title: 'Live Location Tracking',
      description:
          'See every group member on a live map in real time. '
          'No more "where are you?" — everyone stays visible during the trek.',
    ),
    _OnboardingSlide(
      icon: Icons.sos_rounded,
      color: Color(0xFFC0392B),
      title: 'One-Tap SOS Alert',
      description:
          'In an emergency, tap SOS to instantly alert every group member '
          'with your exact coordinates. Help arrives faster.',
    ),
    _OnboardingSlide(
      icon: Icons.group_rounded,
      color: Color(0xFF5D8AA8),
      title: 'Stay Connected',
      description:
          'Group chat, shared pins, and phone shortcuts — all inside '
          'one session. Location sharing stops the moment the trek ends.',
    ),
  ];

  void _goToLogin() async {
    await HiveService.markOnboardingComplete();
    if (mounted) context.go('/login');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0F2F1),
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 12, right: 20),
                child: TextButton(
                  onPressed: _goToLogin,
                  child: const Text(
                    'Skip',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFFF8A65),
                    ),
                  ),
                ),
              ),
            ),

            // Page view
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) =>
                    setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return _SlideWidget(slide: slide);
                },
              ),
            ),

            // Dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _currentPage == index ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _currentPage == index
                        ? const Color(0xFFFF8A65)
                        : const Color(0xFFDDDDDD),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 32),

            // CTA button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _goToLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF8A65),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text(
                    'GET STARTED',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ),
            ),

            // Slide counter
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              child: Text(
                'Slide ${_currentPage + 1} of ${_slides.length}',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: Color(0xFF7F8C8D),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Slide data model ─────────────────────────────────────────────────────────

class _OnboardingSlide {
  final IconData icon;
  final Color color;
  final String title;
  final String description;

  const _OnboardingSlide({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });
}

// ── Slide widget ─────────────────────────────────────────────────────────────

class _SlideWidget extends StatelessWidget {
  final _OnboardingSlide slide;

  const _SlideWidget({required this.slide});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Illustration circle
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              color: slide.color.withAlpha(25),
              shape: BoxShape.circle,
              border: Border.all(
                color: slide.color.withAlpha(60),
                width: 2,
              ),
            ),
            child: Icon(
              slide.icon,
              size: 88,
              color: slide.color,
            ),
          ),

          const SizedBox(height: 48),

          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2C3E50),
            ),
          ),

          const SizedBox(height: 16),

          Text(
            slide.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: Color(0xFF7F8C8D),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}