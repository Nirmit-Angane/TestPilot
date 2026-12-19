import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography roles (`Archivo Black`, `DM Sans`, `JetBrains Mono`) from
/// `testpilot_design_system.md`.
abstract final class AppTypography {
  static TextStyle get displayLg => GoogleFonts.archivoBlack(
        fontSize: 48,
        fontWeight: FontWeight.w400,
        height: 52 / 48,
        letterSpacing: -0.48,
        color: AppColors.textPrimary,
      );

  static TextStyle get displayMd => GoogleFonts.archivoBlack(
        fontSize: 32,
        fontWeight: FontWeight.w400,
        height: 38 / 32,
        letterSpacing: -0.32,
        color: AppColors.textPrimary,
      );

  static TextStyle get titleLg => GoogleFonts.dmSans(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 30 / 24,
        color: AppColors.textPrimary,
      );

  static TextStyle get titleMd => GoogleFonts.dmSans(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 26 / 20,
        color: AppColors.textPrimary,
      );

  static TextStyle get titleSm => GoogleFonts.dmSans(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 22 / 17,
        color: AppColors.textPrimary,
      );

  static TextStyle get bodyLg => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 24 / 16,
        color: AppColors.textPrimary,
      );

  static TextStyle get bodyMd => GoogleFonts.dmSans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        color: AppColors.textSecondary,
      );

  static TextStyle get labelLg => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 20 / 16,
        color: AppColors.textPrimary,
      );

  static TextStyle get labelMd => GoogleFonts.dmSans(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 18 / 13,
        color: AppColors.textPrimary,
      );

  static TextStyle get caption => GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 16 / 12,
        color: AppColors.textTertiary,
      );

  static TextStyle get monoMd => GoogleFonts.jetBrainsMono(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 20 / 13,
        color: AppColors.textPrimary,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      );

  static TextStyle get monoSm => GoogleFonts.jetBrainsMono(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        height: 16 / 11.5,
        color: AppColors.textSecondary,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      );

  static TextTheme get textTheme => TextTheme(
        displayLarge: displayLg,
        displayMedium: displayMd,
        headlineSmall: titleLg,
        titleLarge: titleLg,
        titleMedium: titleMd,
        titleSmall: titleSm,
        bodyLarge: bodyLg,
        bodyMedium: bodyMd,
        bodySmall: caption,
        labelLarge: labelLg,
        labelMedium: labelMd,
        labelSmall: caption,
      );
}
