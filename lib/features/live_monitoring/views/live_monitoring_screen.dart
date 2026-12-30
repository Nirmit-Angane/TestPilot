import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/database/testpilot_database.dart';
import '../../../core/models/qa_models.dart';
import '../../../core/services/native_bridge_service.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/session_video_player_card.dart';
import '../../../shared/widgets/tp_badges.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_cards.dart';
import '../../../shared/widgets/tp_scaffold.dart';
import '../../ai_planner/controllers/ai_planner_controller.dart';
import '../../apk_manager/controllers/apk_manager_controller.dart';
import '../../test_configuration/controllers/test_configuration_controller.dart';
import '../../test_execution/controllers/test_execution_controller.dart';

/// Module E — Live Monitoring & chronological evidence timeline screen.
class LiveMonitoringScreen extends StatefulWidget {
  const LiveMonitoringScreen({super.key});

  /// Route argument: start a run even if an older one is still loaded.
  static const String startNewRun = 'start';

  @override
  State<LiveMonitoringScreen> createState() => _LiveMonitoringScreenState();
}

class _LiveMonitoringScreenState extends State<LiveMonitoringScreen> {
  late final TestExecutionController _exec;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<TestExecutionController>()) {
      Get.put<TestExecutionController>(
        TestExecutionController(
          nativeBridge: Get.find<NativeBridgeService>(),
          database: TestPilotDatabase(),
        ),
        // Must outlive this screen: closing it would stop the run.
        permanent: true,
      );
    }
    _exec = Get.find<TestExecutionController>();

    if (!_exec.isBusy &&
        (_exec.sessionId.value.isEmpty ||
            Get.arguments == LiveMonitoringScreen.startNewRun)) {
      final apk = Get.isRegistered<ApkManagerController>()
          ? Get.find<ApkManagerController>().selectedApk.value
          : null;
      final cfg = Get.isRegistered<TestConfigurationController>()
          ? Get.find<TestConfigurationController>()
          : null;
      final planner = Get.isRegistered<AiPlannerController>()
          ? Get.find<AiPlannerController>()
          : null;

      _exec.startTestSession(
        app: apk,
        objective: cfg?.objective.value ?? 'Autonomous QA exploration',
        depth: cfg?.depth.value ?? TestDepth.quick,
        categories: cfg?.selectedCategories.toList() ?? const <TestCategory>[],
        scenarios: planner?.scenarios.toList() ?? const <TestScenario>[],
        additionalInstructions: cfg?.additionalInstructions.value ?? '',
      );
    }
  }

  /// 30._stop_test_dialog — Confirmation before ending an active run.
  Future<void> _confirmStop() async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Stop the test?', style: AppTypography.titleMd),
        content: Text(
          'Actions so far: ${_exec.realActions.value}. Bugs: ${_exec.discoveredBugs.value}.',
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
              foregroundColor: AppColors.textOnYellow,
            ),
            child: const Text('Stop test'),
          ),
        ],
      ),
    );
    // The run may have ended while the dialog was open.
    if (stop == true && _exec.isRunning.value) await _exec.stopTestSession();
  }

  String _formatClock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Live monitoring',
      bottomBar: TpBottomActionBar(
        child: Obx(() {
          final running = _exec.isRunning.value;
          final paused = _exec.isPaused.value;
          final app = Get.isRegistered<TestPilotStateService>()
              ? Get.find<TestPilotStateService>()
              : null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (running)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TpSecondaryButton(
                        label: paused ? 'Resume' : 'Pause',
                        icon: paused ? Icons.play_arrow : Icons.pause,
                        onPressed: paused
                            ? _exec.resumeTestSession
                            : _exec.pauseTestSession,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TpDangerButton(
                        label: 'Stop',
                        icon: Icons.stop,
                        onPressed: _confirmStop,
                      ),
                    ),
                  ],
                )
              else
                TpPrimaryButton(
                  label: 'View & export QA report',
                  icon: Icons.description_outlined,
                  // Only once this run is saved, so no other report opens.
                  onPressed:
                      (_exec.realActions.value == 0 && _exec.bugs.isEmpty) ||
                          app == null ||
                          !app.testRuns.any(
                            (run) => run.id == _exec.sessionId.value,
                          )
                      ? null
                      : () {
                          app.selectedRunId.value = _exec.sessionId.value;
                          Get.toNamed<void>(AppRoutes.testReport);
                        },
                ),
            ],
          );
        }),
      ),
      body: Obx(() {
        final error = _exec.errorMessage.value;
        final videoPath = _exec.recordedVideoPath.value;
        final isOff = const <String>[
          'accessibility_disabled',
          'service_not_connected',
        ].contains(_exec.errorCode.value);
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            if (!_exec.isRunning.value &&
                videoPath != null &&
                videoPath.isNotEmpty) ...<Widget>[
              SessionVideoPlayerCard(
                videoPath: videoPath,
                onOpenFullReplay: () => Get.toNamed<void>(
                  AppRoutes.videoClip,
                  arguments: videoPath,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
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
                          _exec.targetAppName.value.isEmpty
                              ? 'Target app'
                              : _exec.targetAppName.value,
                          style: AppTypography.titleMd,
                        ),
                      ),
                      TpStatusBadge(
                        label: _exec.sessionStatus.value,
                        color: _exec.isRunning.value
                            ? AppColors.yellow500
                            : (_exec.errorMessage.value != null
                                ? AppColors.sevCritical
                                : AppColors.success),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Session: ${_exec.sessionId.value}',
                    style: AppTypography.monoSm,
                  ),
                  if (_exec.sessionStatus.value ==
                      TestExecutionController.otpStatus)
                    Text(
                      'Type the code in the app, then tap Resume.',
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  if (_exec.endReason.value != null)
                    Text(_exec.endReason.value!, style: AppTypography.bodyMd),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      _LiveMetric(
                        label: 'Elapsed',
                        value: _formatClock(_exec.elapsedSeconds.value),
                      ),
                      _LiveMetric(
                        label: 'Actions',
                        value: '${_exec.completedSteps.value}',
                      ),
                      _LiveMetric(
                        label: 'Passed',
                        value: '${_exec.completedTestCases.value}',
                      ),
                      _LiveMetric(
                        label: 'Failed',
                        value: '${_exec.failedTestCases.value}',
                      ),
                      _LiveMetric(
                        label: 'Issues',
                        value: '${_exec.discoveredBugs.value}',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Icon(
                        _exec.isRecording.value
                            ? Icons.fiber_manual_record
                            : Icons.videocam_off_outlined,
                        size: 16,
                        color: _exec.isRecording.value
                            ? AppColors.sevCritical
                            : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _exec.isRecording.value
                            ? 'Recording active'
                            : 'Recording inactive',
                        style: AppTypography.caption,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Screen: ${_exec.currentScreen.value}',
                          style: AppTypography.monoSm,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpCard(
                borderColor: AppColors.sevCritical,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isOff
                          ? 'Accessibility is off'
                          : (_exec.completedSteps.value > 0
                                ? 'Test stopped with an error'
                                : 'Test could not start'),
                      style: AppTypography.titleSm.copyWith(
                        color: AppColors.sevCritical,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isOff ? 'Turn on TestPilot, then try again.' : error,
                      style: AppTypography.bodyMd,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (isOff) ...<Widget>[
                      TpSecondaryButton(
                        label: 'Open Accessibility settings',
                        onPressed: Get.find<TestPilotStateService>()
                            .openAccessibilitySettings,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    TpSecondaryButton(
                      label: 'Try again',
                      icon: Icons.refresh,
                      onPressed: () => _exec.retry?.call(),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // Demo Mode makes up a crash, so debug builds only.
                    if (kDebugMode)
                    TpSecondaryButton(
                      label: 'Run clearly labelled Demo Mode',
                      icon: Icons.science_outlined,
                      onPressed: () {
                        final session = _exec.activeSession;
                        if (session == null) return;
                        _exec.startDemoSession(
                          app: session.app,
                          objective: session.objective,
                          depth: session.depth,
                          categories: session.categories,
                          scenarios: session.scenarios,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text('Evidence timeline', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            if (_exec.timelineSteps.isEmpty)
              TpCard(
                child: Text(
                  'Waiting for backend events on testpilot/events...',
                  style: AppTypography.bodyMd,
                ),
              )
            else
              ..._exec.timelineSteps.map((TestStep step) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: TpCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 2,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          step.formattedTimestamp,
                          style: AppTypography.monoSm.copyWith(
                            color: AppColors.yellow500,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '— ${step.action}',
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (step.detail.isNotEmpty) ...<Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  step.detail,
                                  style: AppTypography.caption.copyWith(
                                    color: step.status == 'warning' ||
                                            step.status == 'failed'
                                        ? AppColors.sevHigh
                                        : AppColors.textSecondary,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            if (_exec.bugs.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Text('Discovered issues', style: AppTypography.titleSm),
              const SizedBox(height: AppSpacing.sm),
              ..._exec.bugs.map((BugReport bug) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: TpCard(
                    borderColor: AppColors.sevCritical.withValues(alpha: 0.5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            TpSeverityBadge(
                              severity: bug.severity.toLowerCase() == 'critical'
                                  ? BugSeverity.critical
                                  : BugSeverity.high,
                              customLabel: bug.severity,
                            ),
                            Text(
                              bug.verificationStatus,
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(bug.title, style: AppTypography.titleSm),
                        Text(bug.actualResult, style: AppTypography.bodyMd),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        );
      }),
    );
  }
}

class _LiveMetric extends StatelessWidget {
  const _LiveMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface3,
        borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTypography.caption),
          Text(value, style: AppTypography.monoMd),
        ],
      ),
    );
  }
}
