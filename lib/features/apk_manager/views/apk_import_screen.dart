import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/services/native_bridge_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_cards.dart';
import '../../../shared/widgets/tp_scaffold.dart';
import '../controllers/apk_manager_controller.dart';
import '../services/apk_service.dart';

/// Module A — APK import entry screen.
class ApkImportScreen extends StatelessWidget {
  const ApkImportScreen({super.key});

  ApkManagerController _ensureController() {
    if (!Get.isRegistered<ApkManagerController>()) {
      Get.put<ApkManagerController>(
        ApkManagerController(
          apkService: ApkService(nativeBridge: Get.find<NativeBridgeService>()),
        ),
      );
    }
    return Get.find<ApkManagerController>();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _ensureController();

    return TpScaffold(
      showBack: true,
      title: 'Import APK',
      body: Obx(() {
        final loading = controller.isLoading.value;
        final error = controller.errorMessage.value;

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Text(
              'Select an Android .apk file to inspect its package metadata and start a QA session.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              radius: AppDimensions.radiusCardLg,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.yellow500.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.yellow500.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.android,
                      color: AppColors.yellow500,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Choose an Android APK', style: AppTypography.titleMd),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'APK inspection checks file readability, size, package ID, version, and minimum SDK.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMd,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TpPrimaryButton(
                    label: 'Import APK',
                    icon: Icons.upload_file,
                    isLoading: loading,
                    onPressed: () async {
                      final ok = await controller.importApk();
                      if (ok) {
                        Get.toNamed<void>(AppRoutes.apkDetails);
                      }
                    },
                  ),
                ],
              ),
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpCard(
                borderColor: AppColors.sevCritical,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline,
                      color: AppColors.sevCritical,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        error,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.sevCritical,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            const TpPrivacyNote(
              message:
                  'APKs are inspected locally on this phone. Installation always uses Android’s user-approved installer.',
            ),
          ],
        );
      }),
    );
  }
}
