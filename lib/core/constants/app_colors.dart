import 'package:flutter/material.dart';

class AppColors {
  // Primary palette
  static const Color primary = Color(0xFF292929);
  static const Color secondary = Color(0xFF292929);
  static const Color accent = Color(0xFF5D8AA8);

  // Backgrounds
  static const Color background = Color(0xFFFFF9EC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFFFF9EC);

  // Text
  static const Color onSurface = Color(0xFF292929);
  static const Color onSurfaceMuted = Color(0xFF6F6A60);

  // Border
  static const Color border = Color(0xFFE9DFCB);

  // Status
  static const Color success = Color(0xFF0B7A43);
  static const Color error = Color(0xFFE0261B);
  static const Color warning = Color(0xFFB86E00);
  static const Color info = Color(0xFF2980B9);

  // Special
  static const Color darkSurface = Color(0xFF37474F);
  static const Color sosActive = Color(0xFFE0261B);

  // Signal design system. Colour carries meaning only:
  // coral (the line of the logo) = the main action and "live", red = SOS, a person colour = one member.
  static const Color signal = Color(0xFFF78B69); // Main button, live mark
  static const Color tint = Color(0xFFFDE6DA); // Selected row or tab
  static const Color tintText = Color(0xFF292929); // Text and icons on tint
  static const Color row = Color(0xFFF6EEDD); // Fields, list rows, icon tiles
  static const Color location = Color(0xFF0F82FC); // Your own position
  static const Color notice = Color(0xFFFCE9B4); // Warning box

  /// Every member has one colour: on the map, in chat, in lists, on routes.
  static const List<Color> people = [
    Color(0xFF5B8DB8), Color(0xFF8E7CC3), Color(0xFFCF9A2E), Color(0xFF4F9E95),
    Color(0xFFC46F96), Color(0xFF7A9F55), Color(0xFFB07A55), Color(0xFF6877B5),
  ];
  /// 32-bit FNV-1a, so ids that differ by one letter get different colours
  /// and a person keeps the colour after a restart.
  static Color person(String? id) {
    var hash = 0x811c9dc5;
    for (final unit in (id ?? '').codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return people[hash % people.length];
  }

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