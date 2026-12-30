import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';

/// The one message style: solid, at the top so it never covers a button.
/// (GetX's default is see-through and blurred, and ignores the theme.)
void tpSnack(String title, String message) {
  Get.snackbar(
    title,
    message,
    snackPosition: SnackPosition.TOP,
    backgroundColor: AppColors.surface3,
    colorText: AppColors.textPrimary,
    barBlur: 0,
    borderColor: AppColors.outline,
    borderWidth: 1,
    borderRadius: AppDimensions.radiusInput,
    margin: const EdgeInsets.all(AppSpacing.md),
  );
}
