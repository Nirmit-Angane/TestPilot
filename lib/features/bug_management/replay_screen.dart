import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 43._replay, 44._replay_running, and 45._replay_not_reproduced.
class ReplayScreen extends StatefulWidget {
  const ReplayScreen({super.key});

  @override
  State<ReplayScreen> createState() => _ReplayScreenState();
}

class _ReplayScreenState extends State<ReplayScreen> {
  String _mode = 'reproduced'; // running | reproduced | not_reproduced

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();
    final bug = state.activeBug;

    final steps = bug?.stepsToReproduce ??
        const <String>[
          'Open BuggyShop',
          'Log in with the test account',
          'Tap Create account',
          'Type a 70-letter name into Full name',
          'Tap Continue',
        ];

    return TpScaffold(
      showBack: true,
      title: _mode == 'running'
          ? 'Replaying bug'
          : (_mode == 'reproduced' ? 'Replay' : 'Replay result'),
      bottomBar: TpBottomActionBar(
        child: _mode == 'running'
            ? TpDangerButton(
                label: 'Stop',
                onPressed: () => setState(() => _mode = 'reproduced'),
              )
            : (_mode == 'not_reproduced'
                ? TpPrimaryButton(
                    label: 'Mark as fixed',
                    onPressed: () {
                      if (bug != null) {
                        state.updateBugStatus(bug.id, BugStatus.fixed);
                      }
                      Get.back<void>();
                    },
                  )
                : TpPrimaryButton(
                    label: 'Back to bug',
                    onPressed: () {
                      if (bug != null) {
                        state.markBugReproduced(bug.id);
                      }
                      Get.back<void>();
                    },
                  )),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm,
            children: <Widget>[
              ChoiceChip(
                label: const Text('44 Running'),
                selected: _mode == 'running',
                onSelected: (_) => setState(() => _mode = 'running'),
              ),
              ChoiceChip(
                label: const Text('43 Reproduced'),
                selected: _mode == 'reproduced',
                onSelected: (_) => setState(() => _mode = 'reproduced'),
              ),
              ChoiceChip(
                label: const Text('45 Not reproduced'),
                selected: _mode == 'not_reproduced',
                onSelected: (_) => setState(() => _mode = 'not_reproduced'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_mode == 'reproduced') ...<Widget>[
            const TpSeverityBadge(
              severity: BugSeverity.critical,
              customLabel: 'Reproduced • Step 5 of 5',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'The same crash happened at step 5.',
              style: AppTypography.titleMd,
            ),
          ] else if (_mode == 'running') ...<Widget>[
            const TpStatusBadge(
              label: 'Step 4 of 5 • Typing 70-letter name',
              color: AppColors.yellow500,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Running on BuggyShop 1.0.3',
              style: AppTypography.bodyMd,
            ),
          ] else ...<Widget>[
            const TpStatusBadge(
              label: 'Not reproduced • No crash in 5 steps',
              color: AppColors.success,
              icon: Icons.check_circle,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'BuggyShop 1.0.4 handled the 70-letter name without crashing.',
              style: AppTypography.bodyMd,
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          Text('Replayed steps', style: AppTypography.titleSm),
          const SizedBox(height: AppSpacing.sm),
          ...steps.asMap().entries.map((MapEntry<int, String> e) {
            final idx = e.key + 1;
            final isCrashStep = _mode == 'reproduced' && idx == 5;
            final isCurrent = _mode == 'running' && idx == 4;
            final isPending = _mode == 'running' && idx > 4;

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: TpCard(
                child: Row(
                  children: <Widget>[
                    Icon(
                      isCrashStep
                          ? Icons.error_outline
                          : (isCurrent
                              ? Icons.play_circle_outline
                              : (isPending
                                  ? Icons.radio_button_unchecked
                                  : Icons.check_circle)),
                      size: 18,
                      color: isCrashStep
                          ? AppColors.sevCritical
                          : (isCurrent
                              ? AppColors.yellow500
                              : (isPending
                                  ? AppColors.textTertiary
                                  : AppColors.success)),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        '$idx. ${e.value}',
                        style: AppTypography.monoMd,
                      ),
                    ),
                    if (isCurrent)
                      const TpStatusBadge(
                        label: 'Now',
                        color: AppColors.yellow500,
                      ),
                    if (isCrashStep)
                      const TpSeverityBadge(
                        severity: BugSeverity.critical,
                        customLabel: 'Crash caught',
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
