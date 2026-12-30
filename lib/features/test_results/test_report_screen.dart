import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';
import '../github_integration/github_sheets.dart';

/// 39._test_report and 49._export_report_sheet.
class TestReportScreen extends StatelessWidget {
  const TestReportScreen({super.key});

  /// 49._export_report_sheet — Modal sheet to export HTML or PDF report.
  Future<void> _showExportSheet(BuildContext context) {
    var format = 'html';
    var scope = 'whole';
    var includeScreenshots = true;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheetState) {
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
                    Text('Export report', style: AppTypography.titleMd),
                    const SizedBox(height: AppSpacing.md),
                    RadioGroup<String>(
                      groupValue: format,
                      onChanged: (String? v) {
                        if (v != null) setSheetState(() => format = v);
                      },
                      child: Column(
                        children: <Widget>[
                          RadioListTile<String>(
                            value: 'html',
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Web page (HTML)'),
                            subtitle: const Text('Opens in any browser'),
                          ),
                          RadioListTile<String>(
                            value: 'pdf',
                            contentPadding: EdgeInsets.zero,
                            title: const Text('PDF'),
                            subtitle: const Text('Good for clients'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Whole report'),
                            selected: scope == 'whole',
                            onSelected: (_) =>
                                setSheetState(() => scope = 'whole'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ChoiceChip(
                            label: const Text('Selected bugs (2)'),
                            selected: scope == 'selected',
                            onSelected: (_) =>
                                setSheetState(() => scope = 'selected'),
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      value: includeScreenshots,
                      onChanged: (bool v) =>
                          setSheetState(() => includeScreenshots = v),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include screenshots'),
                    ),
                    const TpPrivacyNote(
                      message:
                          'Your test email and password are hidden in the report text. Screenshots and videos can still show them.',
                      backgroundColor: AppColors.surface2,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TpPrimaryButton(
                      label: 'Export and share',
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Get.snackbar(
                          'Report exported',
                          'Generated ${format.toUpperCase()} report locally.',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final run = state.activeReportRun;
      if (run == null) {
        return const TpScaffold(
          showBack: true,
          title: 'Test report',
          body: Center(child: Text('No report selected')),
        );
      }

      return DefaultTabController(
        length: 5,
        child: TpScaffold(
          showBack: true,
          title: 'Test report',
          subtitle: '${run.app.name} ${run.app.version}',
          bottomBar: TpBottomActionBar(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TpSecondaryButton(
                    label: 'Export',
                    icon: Icons.ios_share,
                    onPressed: () => _showExportSheet(context),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TpPrimaryButton(
                    label: 'File all on GitHub',
                    onPressed: () => showFileOnGithubSheet(context),
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.margin,
                  AppSpacing.sm,
                  AppSpacing.margin,
                  AppSpacing.sm,
                ),
                child: Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    if (run.endReason != null)
                      Text(run.endReason!, style: AppTypography.labelMd),
                    Text(
                      run.passed ? '0 bugs' : run.resultLabel,
                      style: AppTypography.labelMd,
                    ),
                    Text(
                      '${run.stepsCompleted} steps',
                      style: AppTypography.monoSm,
                    ),
                    Text(
                      '${run.durationLabel} duration',
                      style: AppTypography.monoSm,
                    ),
                    Text(
                      '${run.screensFound} screens',
                      style: AppTypography.monoSm,
                    ),
                  ],
                ),
              ),
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: AppColors.yellow500,
                labelColor: AppColors.yellow500,
                unselectedLabelColor: AppColors.textSecondary,
                tabs: <Widget>[
                  Tab(text: 'Bugs (${run.bugs.length})'),
                  Tab(text: 'Steps (${run.steps.length})'),
                  Tab(text: 'Possible (${run.possibleBugs.length})'),
                  const Tab(text: 'Screens'),
                  const Tab(text: 'Performance'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[
                    _BugsTab(run: run, state: state),
                    _StepsTab(run: run),
                    _PossibleTab(run: run),
                    _ScreensTab(run: run, state: state),
                    _PerformanceTab(run: run),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _BugsTab extends StatelessWidget {
  const _BugsTab({required this.run, required this.state});

  final TestRunRecord run;
  final TestPilotStateService state;

  @override
  Widget build(BuildContext context) {
    if (run.bugs.isEmpty) {
      return Center(
        child: Text(
          run.didNotRun
              ? 'This test did not run, so nothing was checked.'
              : (run.statusLabel == 'Failed'
                    ? 'The test ended with an error. No bugs were recorded.'
                    : 'No bugs detected in this run.'),
          style: AppTypography.bodyMd,
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.margin),
      itemCount: run.bugs.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final bug = run.bugs[index];
        return TpCard(
          onTap: () {
            state.selectedBugId.value = bug.id;
            Get.toNamed<void>(AppRoutes.bugDetail);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  TpSeverityBadge(severity: bug.severity),
                  Text(
                    'Step ${bug.stepNumber} • ${bug.videoDuration}',
                    style: AppTypography.monoSm,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(bug.title, style: AppTypography.titleSm),
              const SizedBox(height: 4),
              Text(
                '${bug.screenName} — ${bug.errorBanner}',
                style: AppTypography.bodyMd,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PossibleTab extends StatelessWidget {
  const _PossibleTab({required this.run});

  final TestRunRecord run;

  @override
  Widget build(BuildContext context) {
    if (run.possibleBugs.isEmpty) {
      return Center(
        child: Text('No possible bugs flagged.', style: AppTypography.bodyMd),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.margin),
      itemCount: run.possibleBugs.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final item = run.possibleBugs[index];
        return TpCard(
          borderColor: AppColors.sevPossible.withValues(alpha: 0.65),
          onTap: () => Get.toNamed<void>(AppRoutes.possibleBug),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const TpSeverityBadge(severity: BugSeverity.possible),
                  const SizedBox(width: AppSpacing.sm),
                  TpAiChip(label: 'AI ${item.confidencePercent}% sure'),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(item.title, style: AppTypography.titleSm),
              const SizedBox(height: 4),
              Text(
                '${item.expectedSummary} → ${item.actualSummary}',
                style: AppTypography.bodyMd,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StepsTab extends StatelessWidget {
  const _StepsTab({required this.run});

  final TestRunRecord run;

  @override
  Widget build(BuildContext context) {
    if (run.steps.isEmpty) {
      return Center(
        child: Text(
          run.blockedMessage ?? 'No steps recorded in this run.',
          style: AppTypography.bodyMd,
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.margin),
      itemCount: run.steps.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final step = run.steps[index];
        final isCrash = step.status == StepStatus.crash;
        final isWarning = step.status == StepStatus.warning;
        return TpCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Step ${step.stepNumber} • ${step.screenName}',
                    style: AppTypography.labelMd,
                  ),
                  Text(
                    step.timestamp,
                    style: AppTypography.monoSm.copyWith(
                      color: isCrash
                          ? AppColors.sevCritical
                          : (isWarning
                              ? AppColors.warning
                              : AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(step.actionLabel, style: AppTypography.bodyMd),
              if (step.detail.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(step.detail, style: AppTypography.caption),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ScreensTab extends StatelessWidget {
  const _ScreensTab({required this.run, required this.state});

  final TestRunRecord run;
  final TestPilotStateService state;

  @override
  Widget build(BuildContext context) {
    final fullSession = state.sessionForRun(run.id);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TpCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${run.screensFound} distinct screens visited',
                  style: AppTypography.titleSm,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Goal: ${run.goal}',
                  style: AppTypography.bodyMd,
                ),
                if (fullSession != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  TpPrimaryButton(
                    label: 'Open full Markdown / PDF report',
                    onPressed: () => Get.toNamed<void>(
                      AppRoutes.reportPreview,
                      arguments: fullSession,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PerformanceTab extends StatelessWidget {
  const _PerformanceTab({required this.run});

  final TestRunRecord run;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TpCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Status: ${run.statusLabel}',
                  style: AppTypography.titleSm,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${run.stepsCompleted} steps in ${run.durationLabel} • ${run.screensFound} screens',
                  style: AppTypography.monoSm,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
