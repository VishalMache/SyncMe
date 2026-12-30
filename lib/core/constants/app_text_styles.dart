import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Lake design kit: Plus Jakarta Sans for titles and controls, Inter for text.
class AppTextStyles {
  static const String title = 'PlusJakartaSans';
  static const String text = 'Inter';

  static const TextStyle displayLarge = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w800,
    fontSize: 28,
    height: 1.15,
    letterSpacing: -1.1,
    color: AppColors.onSurface,
  );

  static const TextStyle displayMedium = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w800,
    fontSize: 24,
    height: 1.2,
    letterSpacing: -0.9,
    color: AppColors.onSurface,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w700,
    fontSize: 19,
    height: 1.3,
    letterSpacing: -0.6,
    color: AppColors.onSurface,
  );

  static const TextStyle headlineSmall = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w700,
    fontSize: 17,
    height: 1.3,
    letterSpacing: -0.5,
    color: AppColors.onSurface,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: text,
    fontWeight: FontWeight.normal,
    fontSize: 15,
    height: 1.45,
    color: AppColors.onSurface,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: text,
    fontWeight: FontWeight.normal,
    fontSize: 14,
    height: 1.43,
    color: AppColors.onSurface,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: text,
    fontWeight: FontWeight.w500,
    fontSize: 13,
    height: 1.4,
    color: AppColors.onSurfaceMuted,
  );

  static const TextStyle labelLarge = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w700,
    fontSize: 15,
    height: 1.3,
    letterSpacing: -0.4,
  );

  static const TextStyle labelMedium = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    height: 1.3,
    letterSpacing: -0.3,
  );

  static const TextStyle labelSmall = TextStyle(
    fontFamily: text,
    fontWeight: FontWeight.w500,
    fontSize: 12,
    height: 1.33,
  );

  static const TextStyle inviteCode = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w800,
    fontSize: 28,
    height: 1.29,
    letterSpacing: 4.0,
    color: AppColors.onSurface,
  );

  static const TextStyle mapPin = TextStyle(
    fontFamily: title,
    fontWeight: FontWeight.w700,
    fontSize: 11,
    height: 1.27,
    color: AppColors.surface,
  );
}
