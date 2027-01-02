import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/hive_service.dart';
import '../../../core/widgets/lake.dart';
import '../../auth/bloc/auth_bloc.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  // The splash stays for at least this long, so it does not flash by.
  late final Timer _minTime;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _minTime = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) _navigate(context, context.read<AuthBloc>().state);
    });
  }

  @override
  void dispose() {
    _minTime.cancel();
    super.dispose();
  }

  void _navigate(BuildContext context, AuthState state) {
    if (_hasNavigated || !mounted) return;
    if (state is AuthInitial || state is AuthLoading) return;
    _hasNavigated = true;

    if (state is AuthAuthenticated) {
      context.go('/home');
    } else if (state is AuthUnauthenticated || state is AuthError) {
      final destination =
          HiveService.isOnboardingComplete ? '/login' : '/onboarding';
      context.go(destination);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      // Only the final answers matter, not "still loading".
      listenWhen: (_, current) =>
          current is AuthAuthenticated ||
          current is AuthUnauthenticated ||
          current is AuthError,
      listener: (context, state) {
        // Go now if the minimum time is over. If not, the timer does it.
        if (!_minTime.isActive) _navigate(context, state);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            children: [
              // A little above the middle, where the eye rests.
              Align(
                alignment: const Alignment(0, -0.12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LakeLogo(size: 120),
                    const SizedBox(height: 12),
                    Text('SyncMe', style: AppTextStyles.displayLarge),
                  ],
                ),
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.signal,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
