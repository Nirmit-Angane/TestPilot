import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/testpilot_logo.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 37._test_complete and 38._test_complete_no_bugs.
class TestCompleteScreen extends StatelessWidget {
  const TestCompleteScreen({super.key, this.forceNoBugs});

  final bool? forceNoBugs;

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    final run = state.activeReportRun;
    final bugCount = forceNoBugs == true ? 0 : (run?.bugCount ?? 5);
    final noBugs = bugCount == 0;

    return TpScaffold(
      showBack: true,
      title: noBugs ? 'No bugs found' : 'Test complete',
      bottomBar: TpBottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TpPrimaryButton(
              label: noBugs ? 'Run a Standard test' : 'View report',
              onPressed: () {
                if (noBugs) {
                  state.stepBudget.value = 150;
                  Get.offNamed<void>(AppRoutes.newTest);
                } else {
                  Get.offNamed<void>(AppRoutes.testReport);
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TpSecondaryButton(
              label: noBugs ? 'View report' : 'Test again',
              onPressed: () {
                if (noBugs) {
                  Get.offNamed<void>(AppRoutes.testReport);
                } else {
                  Get.offNamed<void>(AppRoutes.newTest);
                }
              },
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: TestPilotLogo(
              size: 64,
              color: noBugs ? AppColors.success : AppColors.yellow500,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              noBugs ? 'No bugs found' : '$bugCount bugs',
              style: AppTypography.displayLg.copyWith(
                color: noBugs ? AppColors.success : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: Text(
              noBugs
                  ? '${run?.app.name ?? 'BuggyShop'} ${run?.app.version ?? '1.0.3'} passed every check in this Quick test.'
                  : '${run?.app.name ?? 'BuggyShop'} ${run?.app.version ?? '1.0.3'} • ${run?.modeLabel ?? 'Goal'}',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricTile(
                  value: '${run?.stepsCompleted ?? 50}',
                  label: 'Steps',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MetricTile(
                  value: run?.durationLabel ?? '4 min 12 s',
                  label: 'Duration',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _MetricTile(
                  value: '${run?.screensFound ?? 14}',
                  label: 'Screens',
                ),
              ),
            ],
          ),
          if (!noBugs && run?.blockedMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            TpCard(
              color: AppColors.surface2,
              borderColor: AppColors.sevHigh.withValues(alpha: 0.45),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.block, color: AppColors.sevHigh),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      run!.blockedMessage!,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: AppTypography.titleSm,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTypography.caption),
        ],
      ),
    );
  }
}
