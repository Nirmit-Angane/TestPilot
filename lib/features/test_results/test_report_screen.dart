import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:printing/printing.dart';

import '../../app/routes/app_routes.dart';
import '../../core/models/qa_models.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/plain_text.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';
import '../reports/services/report_generator.dart';
import '../../shared/widgets/tp_snack.dart';

/// 39._test_report and 49._export_report_sheet.
class TestReportScreen extends StatelessWidget {
  const TestReportScreen({super.key});

  /// 49._export_report_sheet — Save the report as Markdown or share a PDF.
  Future<void> _showExportSheet(BuildContext context, TestSession session) {
    Future<void> attempt(Future<void> Function() action) async {
      try {
        await action();
      } catch (_) {
        tpSnack(
          'Export failed',
          'The report could not be exported. Try again.',
        );
      }
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext ctx) => SafeArea(
        child: SingleChildScrollView(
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
              const TpPrivacyNote(
                message:
                    'Your test email and password are hidden in the report text. Screenshots and videos can still show them, and so can tests saved by an older version.',
                backgroundColor: AppColors.surface2,
              ),
              const SizedBox(height: AppSpacing.lg),
              TpPrimaryButton(
                label: 'Share PDF',
                icon: Icons.ios_share,
                onPressed: () => attempt(() async {
                  await Printing.sharePdf(
                    bytes: await ReportGenerator.generatePdf(session),
                    filename: 'testpilot-report-${session.id}.pdf',
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              TpSecondaryButton(
                label: 'Save .md',
                icon: Icons.save_alt,
                onPressed: () => attempt(() async {
                  await ReportGenerator.saveMarkdownFile(session);
                  tpSnack(
                    'Saved',
                    'Saved as ${ReportGenerator.markdownFileName} inside TestPilot.',
                  );
                }),
              ),
            ],
          ),
        ),
      ),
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
                    // The report text says "completed", so none for a no-run.
                    onPressed:
                        run.didNotRun || state.sessionForRun(run.id) == null
                        ? null
                        : () => _showExportSheet(
                            context,
                            state.sessionForRun(run.id)!,
                          ),
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            // Without this the numbers row is centred, off the page margin.
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      plural(run.stepsCompleted, 'step'),
                      style: AppTypography.monoSm,
                    ),
                    Text(
                      '${run.durationLabel} duration',
                      style: AppTypography.monoSm,
                    ),
                    Text(
                      plural(run.screensFound, 'screen'),
                      style: AppTypography.monoSm,
                    ),
                  ],
                ),
              ),
              _MoreTabsHint(
                child: TabBar(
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
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[
                    _BugsTab(run: run, state: state),
                    _StepsTab(run: run),
                    _PossibleTab(run: run),
                    _ScreensTab(run: run),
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

/// Fades the right edge and shows an arrow while more tabs are off screen.
class _MoreTabsHint extends StatefulWidget {
  const _MoreTabsHint({required this.child});

  final Widget child;

  @override
  State<_MoreTabsHint> createState() => _MoreTabsHintState();
}

class _MoreTabsHintState extends State<_MoreTabsHint> {
  bool _more = false;

  bool _update(ScrollMetrics metrics) {
    final more = metrics.extentAfter > 1;
    if (more != _more) {
      // Metrics can arrive during layout, so wait for the frame to end.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _more = more);
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _update(n.metrics),
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) => _update(n.metrics),
            child: widget.child,
          ),
        ),
        if (_more)
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            // Touches still reach the tabs under it.
            child: IgnorePointer(
              child: Container(
                width: 40,
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      AppColors.surface1.withValues(alpha: 0),
                      AppColors.surface1,
                    ],
                  ),
                ),
                child: const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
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
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.margin),
          child: Text(
            run.didNotRun
                ? 'This test did not run, so nothing was checked.'
                : (run.statusLabel == 'Failed'
                      ? 'The test ended with an error. No bugs were recorded.'
                      : 'No bugs detected in this run.'),
            style: AppTypography.bodyMd,
          ),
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
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.margin),
          child: Text(
            run.blockedMessage ?? 'No steps recorded in this run.',
            style: AppTypography.bodyMd,
          ),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Step ${step.stepNumber} • ${step.screenName}',
                      style: AppTypography.labelMd,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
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
  const _ScreensTab({required this.run});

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
                  '${plural(run.screensFound, 'distinct screen')} visited',
                  style: AppTypography.titleSm,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Goal: ${run.goal}',
                  style: AppTypography.bodyMd,
                ),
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
                  '${plural(run.stepsCompleted, 'step')} in ${run.durationLabel} • ${plural(run.screensFound, 'screen')}',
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
