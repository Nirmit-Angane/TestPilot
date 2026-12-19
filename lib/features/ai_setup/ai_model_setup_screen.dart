import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 18._ai_model_setup — Step 2 of 2 on-device AI model download & readiness.
class AiModelSetupScreen extends StatelessWidget {
  const AiModelSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final progress = state.aiDownloadProgress.value;
      final downloading = state.aiModelDownloading.value;
      final ready = state.aiModelReady.value;
      final percent = (progress * 100).round();
      final downloadedGb = (1.4 * progress).toStringAsFixed(2);

      return TpScaffold(
        showBack: true,
        title: 'On-device AI',
        subtitle: 'Step 2 of 2',
        bottomBar: TpBottomActionBar(
          child: TpPrimaryButton(
            label: ready ? 'Continue to Home' : 'Download model',
            onPressed: ready
                ? () => Get.offAllNamed<void>(AppRoutes.home)
                : state.startAiDownload,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Text('Set up the on-device AI', style: AppTypography.titleLg),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'TestPilot downloads its AI once. After that, tests run without internet.',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              radius: AppDimensions.radiusCardLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'qwen2.5-vl-3b-q4.gguf',
                          style: AppTypography.monoMd.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      TpStatusBadge(
                        label: ready ? 'Ready' : 'Runs on: NPU',
                        color: ready ? AppColors.success : AppColors.yellow500,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text('$percent%', style: AppTypography.displayMd),
                      Text(
                        ready
                            ? '1.40 GB of 1.40 GB • Ready'
                            : '$downloadedGb GB of 1.4 GB • about 2 min left',
                        style: AppTypography.monoSm,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ready ? 1.0 : progress,
                      minHeight: 8,
                      backgroundColor: AppColors.surface4,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        ready ? AppColors.success : AppColors.yellow500,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      TpSecondaryButton(
                        label: downloading ? 'Pause' : (ready ? 'Re-verify' : 'Resume'),
                        expand: false,
                        onPressed: downloading
                            ? state.pauseAiDownload
                            : state.startAiDownload,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TpCard(
              child: Row(
                children: <Widget>[
                  const Icon(Icons.wifi, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Use Wi-Fi for the download.',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Switch(
                    value: state.aiUseWifiOnly.value,
                    onChanged: (bool v) => state.aiUseWifiOnly.value = v,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
