import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../bloc/auth_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_radii.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
          child: Column(
            children: [
              // Top section — logo + illustration
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingXL),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // App icon
                        // App logo
                        SizedBox(
                          width: 80,
                          height: 80,
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: AppSizes.spacingM),
                        Text(
                          'SyncMe',
                          style: AppTextStyles.displayLarge.copyWith(fontSize: 28),
                        ),
                        const SizedBox(height: AppSizes.spacingXS),
                        Text(
                          'Adventure together, safely.',
                          style: AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted),
                        ),
                        const SizedBox(height: 48),

                        // Hero illustration placeholder
                        Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.terrain_rounded,
                            size: 100,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Bottom sheet
              Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(AppRadii.xxl),
                    topRight: Radius.circular(AppRadii.xxl),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(AppSizes.spacingXL, AppSizes.spacingXL, AppSizes.spacingXL, 40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Drag handle
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: AppSizes.spacingXL),

                    Text(
                      'Welcome to SyncMe',
                      style: AppTextStyles.headlineMedium,
                    ),
                    const SizedBox(height: AppSizes.spacingXS),
                    Text(
                      'Sign in to keep your group safe\non your next trip.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceMuted, height: 1.5),
                    ),
                    const SizedBox(height: AppSizes.spacingXXL),

                    // Google sign-in button
                    BlocBuilder<AuthBloc, AuthState>(
                      builder: (context, state) {
                        final isLoading = state is AuthLoading;

                        return SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: OutlinedButton(
                            onPressed: isLoading
                                ? null
                                : () => context
                                    .read<AuthBloc>()
                                    .add(const GoogleSignInRequested()),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF1F1F1F),
                              side: const BorderSide(color: Color(0xFF747775)),
                              shape: const StadiumBorder(),
                              textStyle: AppTextStyles.labelLarge,
                            ),
                            child: isLoading
                                ? const SizedBox.square(
                                    dimension: 24,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5))
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.asset(
                                          'assets/images/google_logo.png',
                                          width: 22,
                                          height: 22),
                                      const SizedBox(width: 12),
                                      const Text('Sign in with Google'),
                                    ],
                                  ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: AppSizes.spacingXL),

                    // Legal
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _LegalLink(text: 'Terms of Service', onTap: () => context.push('/terms')),
                        Text(
                          ' · ',
                          style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceMuted),
                        ),
                        _LegalLink(text: 'Privacy Policy', onTap: () => context.push('/privacy')),
                      ],
                    ),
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

class _LegalLink extends StatelessWidget {
  final String text;
  final VoidCallback onTap;

  const _LegalLink({required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        text,
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.accent,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}