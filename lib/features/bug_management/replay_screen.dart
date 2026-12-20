import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// Reproduction steps checklist screen (automated live replay coming soon).
class ReplayScreen extends StatelessWidget {
  const ReplayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    final bug = state.activeBug;
    final steps = bug?.stepsToReproduce ?? const <String>[];

    return TpScaffold(
      showBack: true,
      title: 'Reproduction steps',
      bottomBar: TpBottomActionBar(
        child: TpPrimaryButton(
          label: 'Back to bug',
          onPressed: () => Get.back<void>(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          const Row(
            children: <Widget>[
              TpStatusBadge(
                label: 'Automated replay: Coming soon',
                color: AppColors.info,
                showDot: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (bug != null) ...<Widget>[
            Text(bug.title, style: AppTypography.titleMd),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Follow these recorded steps to reproduce manually:',
              style: AppTypography.bodyMd,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (steps.isEmpty)
            TpCard(
              child: Text(
                'No reproduction steps were recorded for this finding.',
                style: AppTypography.bodyMd,
              ),
            )
          else
            ...steps.asMap().entries.map((MapEntry<int, String> e) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TpCard(
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: AppColors.yellow500,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          '${e.key + 1}. ${e.value}',
                          style: AppTypography.monoMd,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
