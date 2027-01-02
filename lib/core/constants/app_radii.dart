import 'package:flutter/material.dart';

class AppRadii {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double full = 999;

  // BorderRadius helpers
  static const BorderRadius borderXS = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius borderS = BorderRadius.all(Radius.circular(s));
  static const BorderRadius borderM = BorderRadius.all(Radius.circular(m));
  static const BorderRadius borderL = BorderRadius.all(Radius.circular(l));
  static const BorderRadius borderXL = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderXXL = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius borderFull =
      BorderRadius.all(Radius.circular(full));

  // Lake design kit
  static const BorderRadius borderRow = BorderRadius.all(Radius.circular(16));
  static const BorderRadius borderInput = BorderRadius.all(Radius.circular(14));

  // Bottom sheet top corners only
  static const BorderRadius bottomSheet = BorderRadius.only(
    topLeft: Radius.circular(28),
    topRight: Radius.circular(28),
  );
}