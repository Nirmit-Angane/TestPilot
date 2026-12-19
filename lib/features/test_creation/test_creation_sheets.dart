import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_buttons.dart';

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
Future<void> showReadyToStartSheet(BuildContext context) {
  final state = Get.find<TestPilotStateService>();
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
              const _ReadyCheckItem(
                icon: Icons.check_circle,
                color: AppColors.success,
                label: 'AI ready on this phone',
              ),
              const _ReadyCheckItem(
                icon: Icons.check_circle,
                color: AppColors.success,
                label: 'Accessibility on',
              ),
              const _ReadyCheckItem(
                icon: Icons.check_circle,
                color: AppColors.success,
                label: 'Test bubble allowed',
              ),
              const _ReadyCheckItem(
                icon: Icons.battery_5_bar,
                color: AppColors.textSecondary,
                label: 'Battery 64%',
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
                label: 'Start test',
                onPressed: () {
                  Navigator.of(ctx).pop();
                  state.startLiveTest();
                  Get.toNamed<void>(AppRoutes.liveTest);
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
