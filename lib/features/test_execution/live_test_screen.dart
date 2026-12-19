import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/testpilot_logo.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 28._live_test, 29._live_test_crash_caught, and 30._stop_test_dialog.
class LiveTestScreen extends StatelessWidget {
  const LiveTestScreen({super.key});

  String _formatElapsed(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// 30._stop_test_dialog — Confirmation dialog before ending an active run.
  Future<void> _showStopTestDialog(
    BuildContext context,
    TestPilotStateService state,
  ) async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text('Stop the test?', style: AppTypography.titleMd),
          content: Text(
            'You already have ${state.liveStep.value} steps and ${state.liveCrashCaught.value ? 1 : 0} bug saved. You can still view the report.',
            style: AppTypography.bodyMd,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep testing'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.sevCritical,
                foregroundColor: AppColors.textPrimary,
              ),
              child: const Text('Stop and view report'),
            ),
          ],
        );
      },
    );
    if (stop == true) {
      state.stopLiveTest();
      Get.offNamed<void>(AppRoutes.testComplete);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final app = state.selectedApp.value;
      final step = state.liveStep.value;
      final total = state.liveTotalSteps.value;
      final paused = state.livePaused.value;
      final crashCaught = state.liveCrashCaught.value;
      final elapsed = _formatElapsed(state.liveElapsedSeconds.value);
      final run = state.activeReportRun;
      final steps = run?.steps ?? const <TestStepRecord>[];

      return TpScaffold(
        showBack: true,
        title: 'Testing ${app.name}',
        subtitle: 'Recording $elapsed • Step $step of $total',
        actions: <Widget>[
          IconButton(
            onPressed: () => Get.toNamed<void>(AppRoutes.overlayPreview),
            icon: const Icon(Icons.picture_in_picture_alt_outlined),
            tooltip: 'Overlay bubble states',
          ),
        ],
        bottomBar: TpBottomActionBar(
          child: Row(
            children: <Widget>[
              Expanded(
                child: TpSecondaryButton(
                  label: paused ? 'Resume' : 'Pause',
                  icon: paused ? Icons.play_arrow : Icons.pause,
                  onPressed: state.toggleLivePause,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TpDangerButton(
                  label: 'Stop test',
                  icon: Icons.stop,
                  onPressed: () => _showStopTestDialog(context, state),
                ),
              ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                TpStatusBadge(
                  label: crashCaught
                      ? 'Crash caught'
                      : (paused ? 'Paused' : 'Recording $elapsed'),
                  color: crashCaught
                      ? AppColors.sevCritical
                      : (paused ? AppColors.warning : AppColors.yellow500),
                ),
                Text(
                  '${state.liveScreensFound.value} screens found',
                  style: AppTypography.monoSm,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (crashCaught) ...<Widget>[
              // 29._live_test_crash_caught
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
                  border: Border.all(color: AppColors.sevCritical, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const HazardStripeBar(height: 6),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const TpSeverityBadge(
                                severity: BugSeverity.critical,
                                customLabel: 'Crash caught',
                              ),
                              const Spacer(),
                              Text('02:08', style: AppTypography.monoSm),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'App crashed — restarting',
                            style: AppTypography.titleSm,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Create account → tap Create',
                            style: AppTypography.monoSm,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.sevCritical.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusInput,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.error_outline,
                                  color: AppColors.sevCritical,
                                  size: 18,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  '${app.name} keeps stopping',
                                  style: AppTypography.labelMd.copyWith(
                                    color: AppColors.sevCritical,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            children: const <Widget>[
                              TpSeverityBadge(
                                severity: BugSeverity.critical,
                                customLabel: '1 Critical',
                              ),
                              TpSeverityBadge(
                                severity: BugSeverity.high,
                                customLabel: '0 High',
                              ),
                              TpSeverityBadge(
                                severity: BugSeverity.medium,
                                customLabel: '0 Medium',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ] else ...<Widget>[
              // 28._live_test target app live preview card
              TpCard(
                color: AppColors.surface2,
                radius: AppDimensions.radiusCardLg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.person_add_outlined,
                          size: 18,
                          color: AppColors.yellow500,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text('Create account', style: AppTypography.titleSm),
                        const Spacer(),
                        Text(app.name, style: AppTypography.caption),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surface1,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusInput,
                        ),
                        border: Border.all(color: AppColors.yellow500),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Full name', style: AppTypography.caption),
                          const SizedBox(height: 2),
                          Text(
                            'AaravindhakrishnanSubramanianThirumalai...',
                            style: AppTypography.monoSm.copyWith(
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Email: test@buggyshop.in • Password: ••••••••',
                      style: AppTypography.monoSm,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TpCard(
                color: AppColors.surface3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const TpAiChip(),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          paused ? 'Paused' : 'Running now',
                          style: AppTypography.labelMd.copyWith(
                            color: paused
                                ? AppColors.warning
                                : AppColors.yellow500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Typing a 70-letter name into Full name',
                      style: AppTypography.titleSm,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Checking how the form handles long text',
                      style: AppTypography.bodyMd,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text('Target: Full name field', style: AppTypography.monoSm),
                        Text('Bugs so far: None yet', style: AppTypography.caption),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            // State simulation controls for inspecting 28, 29, 31-36, 37-38
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                ActionChip(
                  label: Text(
                    crashCaught ? 'Show normal run' : 'Simulate crash',
                  ),
                  onPressed: () => state.liveCrashCaught.toggle(),
                ),
                ActionChip(
                  label: const Text('Simulate OTP pause'),
                  onPressed: () => Get.toNamed<void>(AppRoutes.otpPause),
                ),
                ActionChip(
                  label: const Text('Finish test'),
                  onPressed: () {
                    state.stopLiveTest();
                    Get.offNamed<void>(AppRoutes.testComplete);
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              crashCaught ? 'Recent steps' : 'Steps',
              style: AppTypography.titleSm,
            ),
            const SizedBox(height: AppSpacing.sm),
            ...steps.map((TestStepRecord item) {
              final isCrash = item.status == StepStatus.crash;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TpCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        isCrash ? Icons.error_outline : Icons.check_circle,
                        size: 18,
                        color: isCrash
                            ? AppColors.sevCritical
                            : AppColors.success,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Step ${item.stepNumber} • ${item.actionLabel}',
                              style: AppTypography.labelMd,
                            ),
                            Text(
                              '${item.screenName} • ${item.timestamp}',
                              style: AppTypography.monoSm,
                            ),
                          ],
                        ),
                      ),
                      if (isCrash)
                        const TpSeverityBadge(
                          severity: BugSeverity.critical,
                          customLabel: 'Crash',
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
    });
  }
}
