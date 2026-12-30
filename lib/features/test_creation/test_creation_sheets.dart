import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/database/testpilot_database.dart';
import '../../core/models/qa_models.dart';
import '../../core/services/native_bridge_service.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../test_execution/controllers/test_execution_controller.dart';

/// 26._voice_goal_sheet — On-device voice goal capture modal sheet.
Future<String?> showVoiceGoalSheet(BuildContext context) {
  const recognizedGoal = 'Sign up, then add something to the cart';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.margin,
            AppSpacing.lg,
            AppSpacing.margin,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surface4,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Say what to test', style: AppTypography.titleMd),
              const SizedBox(height: 4),
              Text('Listening on this phone', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.yellow500.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.yellow500, width: 2),
                ),
                child: const Icon(
                  Icons.mic,
                  color: AppColors.yellow500,
                  size: 32,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Text(
                  '"$recognizedGoal"',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLg,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TpSecondaryButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TpPrimaryButton(
                      label: 'Use this goal',
                      onPressed: () => Navigator.of(ctx).pop(recognizedGoal),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// 27._ready_to_start_sheet — Pre-flight readiness checklist modal sheet.
Future<void> showReadyToStartSheet(BuildContext context) async {
  final state = Get.find<TestPilotStateService>();
  await state.refreshPermissions();
  if (!context.mounted) return;
  final accessibilityOn = state.accessibilityEnabled.value;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.margin,
            AppSpacing.lg,
            AppSpacing.margin,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.surface4,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Ready to test ${state.selectedApp.value.name}',
                style: AppTypography.titleMd,
              ),
              const SizedBox(height: AppSpacing.lg),
              _ReadyCheckItem(
                icon: state.aiModelReady.value
                    ? Icons.check_circle
                    : Icons.offline_bolt_outlined,
                color: state.aiModelReady.value
                    ? AppColors.success
                    : AppColors.yellow500,
                label: state.aiModelReady.value
                    ? 'AI ready on this phone'
                    : 'Rules-only mode ready',
              ),
              _ReadyCheckItem(
                icon: accessibilityOn
                    ? Icons.check_circle
                    : Icons.info_outline,
                color: accessibilityOn ? AppColors.success : AppColors.warning,
                label: accessibilityOn
                    ? 'Accessibility on'
                    : 'Accessibility is off',
              ),
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(color: AppColors.outline),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.screen_share_outlined,
                      size: 20,
                      color: AppColors.yellow500,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Android will ask to record the screen. Choose "Entire screen".',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              TpPrimaryButton(
                label: accessibilityOn ? 'Start test' : 'Turn on Accessibility',
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (!accessibilityOn) {
                    Get.toNamed<void>(AppRoutes.permissionAccessibility);
                    return;
                  }
                  final target = state.selectedApp.value;
                  final exec = Get.isRegistered<TestExecutionController>()
                      ? Get.find<TestExecutionController>()
                      : Get.put<TestExecutionController>(
                          TestExecutionController(
                            nativeBridge: Get.find<NativeBridgeService>(),
                            database: TestPilotDatabase(),
                          ),
                          permanent: true,
                        );
                  final depth = TestDepth.values.firstWhere(
                    (TestDepth d) => d.maxSteps == state.stepBudget.value,
                    orElse: () => TestDepth.quick,
                  );
                  final objective = state.followGoalMode.value &&
                          state.goalText.value.trim().isNotEmpty
                      ? state.goalText.value.trim()
                      : 'Autonomous exploration';
                  if (exec.isBusy) {
                    Get.snackbar(
                      'A test is already running',
                      'Stop it before you start another.',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                    Get.toNamed<void>(AppRoutes.liveMonitoring);
                    return;
                  }
                  unawaited(
                    exec.startTestSession(
                      app: ApkMetadata(
                        filePath: '',
                        fileSizeBytes: 0,
                        appName: target.name,
                        packageName: target.packageName,
                        versionName: target.version.isEmpty ? '1.0.0' : target.version,
                        versionCode: 1,
                        minSdk: 30,
                        isInstalled: true,
                      ),
                      objective: objective,
                      depth: depth,
                    ),
                  );
                  Get.toNamed<void>(AppRoutes.liveMonitoring);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TpSecondaryButton(
                label: 'Cancel',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ReadyCheckItem extends StatelessWidget {
  const _ReadyCheckItem({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}
