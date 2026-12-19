import 'package:flutter/material.dart';

/// Dark-first crash-test lab color palette from `testpilot_design_system.md`.
abstract final class AppColors {
  // Brand yellow scale
  static const Color yellow50 = Color(0xFFFFF9DB);
  static const Color yellow100 = Color(0xFFFFF0A8);
  static const Color yellow200 = Color(0xFFFFE470);
  static const Color yellow300 = Color(0xFFFFD938);
  static const Color yellow400 = Color(0xFFFFCE0F);
  static const Color yellow500 = Color(0xFFF5C400);
  static const Color yellow600 = Color(0xFFCCA300);
  static const Color yellow700 = Color(0xFFA38200);
  static const Color yellow800 = Color(0xFF7A6100);
  static const Color yellow900 = Color(0xFF524100);

  static const Color primary = yellow500;
  static const Color onPrimary = Color(0xFF17181B);
  static const Color textOnYellow = Color(0xFF17181B);

  // Graphite surface tiers
  static const Color surface0 = Color(0xFF0F1012);
  static const Color surface1 = Color(0xFF17181B);
  static const Color surface2 = Color(0xFF1E2024);
  static const Color surface3 = Color(0xFF26282D);
  static const Color surface4 = Color(0xFF303339);

  // Aliases
  static const Color background = surface1;
  static const Color surface = surface1;
  static const Color surfaceElevated = surface3;
  static const Color outline = Color(0xFF3A3D44);
  static const Color border = outline;

  // Text hierarchy
  static const Color textPrimary = Color(0xFFF2F2F3);
  static const Color textSecondary = Color(0xFFA7ABB3);
  static const Color textTertiary = Color(0xFF848890);
  static const Color textMuted = textTertiary;

  // Semantic & severity colors
  static const Color sevCritical = Color(0xFFFF5A4E);
  static const Color sevHigh = Color(0xFFFF8A3D);
  static const Color sevMedium = Color(0xFFF2B233);
  static const Color sevLow = Color(0xFF6E95FF);
  static const Color sevPossible = Color(0xFFB9A6FF);

  static const Color success = Color(0xFF3DBE7A);
  static const Color info = Color(0xFF6E95FF);
  static const Color warning = sevMedium;
  static const Color error = sevCritical;

  static const Color primaryContainer = Color(0xFF2C250B);
}
