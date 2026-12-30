import 'package:flutter/material.dart';

class AppColors {
  // Primary palette
  static const Color primary = Color(0xFFFC794A);
  static const Color secondary = Color(0xFF18191B);
  static const Color accent = Color(0xFF5D8AA8);

  // Backgrounds
  static const Color background = Color(0xFFF7F8FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF7F8FA);

  // Text
  static const Color onSurface = Color(0xFF18191B);
  static const Color onSurfaceMuted = Color(0xFF595F66);

  // Border
  static const Color border = Color(0xFFE4E7EB);

  // Status
  static const Color success = Color(0xFF12623A);
  static const Color error = Color(0xFFC32024);
  static const Color warning = Color(0xFFE67E22);
  static const Color info = Color(0xFF2980B9);

  // Special
  static const Color darkSurface = Color(0xFF37474F);
  static const Color sosActive = Color(0xFFC32024);

  // Lake design kit
  static const Color tint = Color(0xFFFFE6D9); // Active tab, icon tiles
  static const Color tintText = Color(0xFFAB3404); // Text and icons on tint
  static const Color row = Color(0xFFF1F3F5); // List rows on a white sheet
  static const Color location = Color(0xFF0F82FC); // Your own position

  // Route polyline colors (map)
  static const Color route1 = Color(0xFF2196F3);
  static const Color route2 = Color(0xFFF44336);
  static const Color route3 = Color(0xFF4CAF50);
  static const Color route4 = Color(0xFF9C27B0);
  static const Color route5 = Color(0xFFFF9800);
  static const Color route6 = Color(0xFF00BCD4);
  static const Color route7 = Color(0xFFE91E63);
  static const Color route8 = Color(0xFF795548);

  static const List<Color> routeColors = [
    route1, route2, route3, route4,
    route5, route6, route7, route8,
  ];
}