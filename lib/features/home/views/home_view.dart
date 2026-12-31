import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/plain_text.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/widgets/testpilot_logo.dart';
import '../../../shared/widgets/tp_badges.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_cards.dart';
import '../../../shared/widgets/tp_scaffold.dart';

/// 19._home_empty_state, 20._home, and 21._home_test_running.
class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final runs = state.testRuns;
      final activeTest = state.hasActiveTest.value;
      final aiReady = state.aiModelReady.value;
      final isEmpty = runs.isEmpty && !activeTest;

      return TpScaffold(
        bottomNavIndex: 0,
        leading: const Padding(
          padding: EdgeInsets.only(left: AppSpacing.margin),
          child: Center(child: TestPilotLogo(size: 28)),
        ),
        title: 'TestPilot',
        actions: <Widget>[
          Padding(
            // TpScaffold adds 8; together they make the page margin.
            padding: const EdgeInsets.only(
              right: AppSpacing.margin - AppSpacing.sm,
            ),
            child: GestureDetector(
              onTap: () => Get.toNamed<void>(AppRoutes.aiSetup),
              child: TpStatusBadge(
                label: aiReady ? 'AI ready' : 'Setup AI',
                color: aiReady ? AppColors.success : AppColors.warning,
              ),
            ),
          ),
        ],
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            if (activeTest) ...<Widget>[
              _RunningTestBanner(state: state),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (isEmpty)
              _EmptyHomeHero(
                onStartNew: () => Get.toNamed<void>(AppRoutes.chooseApp),
              )
            else
              _PopulatedHomeHero(
                state: state,
                latestRun: runs.isNotEmpty ? runs.first : null,
              ),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  Text('Recent tests', style: AppTypography.titleSm),
                  if (runs.isNotEmpty)
                    TextButton(
                      onPressed: () => Get.offAllNamed<void>(AppRoutes.history),
                      child: Text(
                        'See all',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.yellow500,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (runs.isEmpty)
              TpCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: <Widget>[
                    Text('No tests yet.', style: AppTypography.titleSm),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Your reports and bug clips will appear here.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd,
                    ),
                  ],
                ),
              )
            else
              ...runs.take(3).map((TestRunRecord run) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _RecentRunTile(
                    run: run,
                    onTap: () {
                      state.selectedRunId.value = run.id;
                      Get.toNamed<void>(AppRoutes.testReport);
                    },
                  ),
                );
              }),
            if (!isEmpty && !state.testAccount.value.isConfigured) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpCard(
                color: AppColors.surface3,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.lock_outline,
                      color: AppColors.yellow500,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        'Add a test account so TestPilot can test screens after login.',
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    TpSecondaryButton(
                      label: 'Add',
                      expand: false,
                      onPressed: () => Get.toNamed<void>(AppRoutes.testAccount),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

class _EmptyHomeHero extends StatelessWidget {
  const _EmptyHomeHero({required this.onStartNew});

  final VoidCallback onStartNew;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      radius: AppDimensions.radiusCardLg,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Test your first app', style: AppTypography.titleMd),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pick an installed app or import an APK and TestPilot will test it and save the real results here.',
            style: AppTypography.bodyMd,
          ),
          const SizedBox(height: AppSpacing.lg),
          TpPrimaryButton(
            label: 'New test',
            icon: Icons.play_arrow_rounded,
            onPressed: onStartNew,
          ),
          const SizedBox(height: AppSpacing.sm),
          TpSecondaryButton(
            label: 'Import APK',
            icon: Icons.upload_file,
            onPressed: () => Get.toNamed<void>(AppRoutes.apkImport),
          ),
        ],
      ),
    );
  }
}

class _PopulatedHomeHero extends StatelessWidget {
  const _PopulatedHomeHero({required this.state, required this.latestRun});

  final TestPilotStateService state;
  final TestRunRecord? latestRun;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TpCard(
          radius: AppDimensions.radiusCardLg,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Test an app', style: AppTypography.titleSm),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Pick an app on this phone. TestPilot does the rest.',
                style: AppTypography.bodyMd,
              ),
              const SizedBox(height: AppSpacing.lg),
              TpPrimaryButton(
                label: state.hasActiveTest.value
                    ? 'Start a new test'
                    : 'New test',
                icon: Icons.add_circle_outline,
                onPressed: () => Get.toNamed<void>(AppRoutes.chooseApp),
              ),
              const SizedBox(height: AppSpacing.sm),
              TpSecondaryButton(
                label: 'Import APK',
                icon: Icons.upload_file,
                onPressed: () => Get.toNamed<void>(AppRoutes.apkImport),
              ),
              if (latestRun != null) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                InkWell(
                  onTap: () {
                    state.selectedApp.value = latestRun!.app;
                    Get.toNamed<void>(AppRoutes.newTest);
                  },
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface3,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.radiusInput,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.shopping_bag_outlined,
                          size: 18,
                          color: AppColors.yellow500,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Test ${latestRun!.app.name} again',
                            style: AppTypography.labelMd,
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (latestRun != null && !state.hasActiveTest.value) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          _LastTestSummaryCard(
            run: latestRun!,
            onTap: () {
              state.selectedRunId.value = latestRun!.id;
              Get.toNamed<void>(AppRoutes.testReport);
            },
          ),
        ],
      ],
    );
  }
}

class _RunningTestBanner extends StatelessWidget {
  const _RunningTestBanner({required this.state});

  final TestPilotStateService state;

  @override
  Widget build(BuildContext context) {
    return TpCard(
      color: AppColors.surface3,
      borderColor: AppColors.yellow500,
      radius: AppDimensions.radiusCardLg,
      child: Row(
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: AppColors.yellow500,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Testing ${state.selectedApp.value.name}',
                  style: AppTypography.titleSm,
                ),
                Text(
                  'Step ${state.liveStep.value} of ${state.liveTotalSteps.value}',
                  style: AppTypography.monoSm.copyWith(
                    color: AppColors.yellow500,
                  ),
                ),
              ],
            ),
          ),
          TpSecondaryButton(
            label: 'Open',
            expand: false,
            onPressed: () => Get.toNamed<void>(AppRoutes.liveMonitoring),
          ),
        ],
      ),
    );
  }
}

class _LastTestSummaryCard extends StatelessWidget {
  const _LastTestSummaryCard({required this.run, required this.onTap});

  final TestRunRecord run;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final resultLabel = run.passed
        ? '${run.statusLabel} · 0 bugs'
        : run.resultLabel;
    final resultColor = run.passed
        ? AppColors.success
        : (run.didNotRun ? AppColors.warning : AppColors.sevCritical);

    return TpCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                Text('Last test · ${run.dateLabel}', style: AppTypography.labelMd),
                TpStatusBadge(label: resultLabel, color: resultColor),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              const Icon(
                Icons.android_outlined,
                color: AppColors.yellow500,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${run.app.name} ${run.app.version}',
                  style: AppTypography.titleSm,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Tested: ${run.goal}', style: AppTypography.bodyMd),
          const SizedBox(height: AppSpacing.md),
          if (!run.didNotRun)
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              _StatPill(value: plural(run.bugCount, 'bug'), highlight: run.bugCount > 0),
              _StatPill(value: plural(run.stepsCompleted, 'step')),
              _StatPill(value: '${run.durationLabel} duration'),
              _StatPill(value: plural(run.screensFound, 'screen')),
            ],
          ),
          if (run.bugs.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.sevCritical.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.error_outline,
                    size: 16,
                    color: AppColors.sevCritical,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '${run.bugs.first.screenName} • ${run.bugs.first.errorBanner}',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.sevCritical,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (run.blockedMessage != null &&
              run.blockedMessage!.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      run.blockedMessage!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.warning,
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

class _StatPill extends StatelessWidget {
  const _StatPill({required this.value, this.highlight = false});

  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.sevCritical.withValues(alpha: 0.14)
            : AppColors.surface3,
        borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
      ),
      child: Text(
        value,
        style: AppTypography.monoSm.copyWith(
          color: highlight ? AppColors.sevCritical : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _RecentRunTile extends StatelessWidget {
  const _RecentRunTile({required this.run, required this.onTap});

  final TestRunRecord run;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bugText = run.resultLabel;
    final bugColor = run.passed
        ? AppColors.success
        : (run.didNotRun ? AppColors.warning : AppColors.sevCritical);

    return TpCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Icon(
            switch (run.app.iconKey) {
              'fitness' => Icons.monitor_heart_outlined,
              'notes' => Icons.edit_note,
              'wallet' => Icons.account_balance_wallet_outlined,
              _ => Icons.android_outlined,
            },
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${run.app.name} ${run.app.version}',
                  style: AppTypography.labelLg,
                ),
                Text(
                  '${run.goal} • ${run.dateLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                const SizedBox(height: AppSpacing.xs),
                TpStatusBadge(label: bugText, color: bugColor),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
