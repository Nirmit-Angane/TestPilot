import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';
import '../github_integration/github_sheets.dart';

/// 40._bug_detail and 41._bug_detail_reproduced.
class BugDetailScreen extends StatelessWidget {
  const BugDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final run = state.activeReportRun;
      final bugs = run?.bugs ?? const <BugFinding>[];
      final bug = state.activeBug;
      if (bug == null) {
        return const TpScaffold(
          showBack: true,
          title: 'Bug detail',
          body: Center(child: Text('No bug selected')),
        );
      }

      final currentIdx = bugs.indexWhere((BugFinding b) => b.id == bug.id);

      return TpScaffold(
        showBack: true,
        title: 'Bug ${currentIdx + 1} of ${bugs.length}',
        actions: <Widget>[
          IconButton(
            onPressed: currentIdx > 0
                ? () => state.selectedBugId.value = bugs[currentIdx - 1].id
                : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            onPressed: currentIdx < bugs.length - 1
                ? () => state.selectedBugId.value = bugs[currentIdx + 1].id
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
        bottomBar: TpBottomActionBar(
          child: Row(
            children: <Widget>[
              Expanded(
                child: TpSecondaryButton(
                  label: 'Repro steps',
                  icon: Icons.checklist_rtl,
                  onPressed: () => Get.toNamed<void>(AppRoutes.replay),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TpPrimaryButton(
                  label: bug.githubIssueNumber != null
                      ? 'Filed #${bug.githubIssueNumber}'
                      : 'File on GitHub',
                  onPressed: () => showFileOnGithubSheet(context, bug: bug),
                ),
              ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            if (bug.isReproduced) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.sevCritical.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                  border: Border.all(
                    color: AppColors.sevCritical.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    const TpSeverityBadge(
                      severity: BugSeverity.critical,
                      customLabel: 'REPRODUCED',
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Reproduced: same crash at step 5',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.sevCritical,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            // Inline video preview card
            TpCard(
              onTap: () => Get.toNamed<void>(AppRoutes.videoClip),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.yellow500.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(
                        AppDimensions.radiusThumbnail,
                      ),
                    ),
                    child: const Icon(
                      Icons.play_arrow,
                      color: AppColors.yellow500,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(bug.videoClipName, style: AppTypography.monoMd),
                        Text(
                          '0:10 / ${bug.videoDuration} • Tap for fullscreen',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.fullscreen, color: AppColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // Before / After comparison
            Row(
              children: <Widget>[
                Expanded(
                  child: TpCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Before', style: AppTypography.caption),
                        const SizedBox(height: 4),
                        Text(bug.screenName, style: AppTypography.labelLg),
                        Text('Form filled', style: AppTypography.bodyMd),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TpCard(
                    borderColor: AppColors.sevCritical.withValues(alpha: 0.5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'After',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.sevCritical,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          bug.errorBanner,
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.sevCritical,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                TpSeverityBadge(severity: bug.severity),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Step ${bug.stepNumber} — ${bug.screenName}',
                  style: AppTypography.monoSm,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(bug.title, style: AppTypography.titleLg),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Steps to reproduce', style: AppTypography.titleSm),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: bug.stepsToReproduce.join('\n')),
                    );
                    Get.snackbar(
                      'Copied',
                      'Steps copied to clipboard.',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                  },
                  icon: const Icon(Icons.content_copy, size: 18),
                ),
              ],
            ),
            ...bug.stepsToReproduce.asMap().entries.map((e) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${e.key + 1}. ${e.value}',
                  style: AppTypography.monoMd,
                ),
              );
            }),
            const SizedBox(height: AppSpacing.lg),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Expected', style: AppTypography.caption),
                  Text(
                    bug.expected,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Actual', style: AppTypography.caption),
                  Text(
                    bug.actual,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.sevCritical,
                    ),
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
                      Text('What TestPilot thinks', style: AppTypography.titleSm),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(bug.aiHypothesis, style: AppTypography.bodyMd),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TpCard(
              color: AppColors.surface0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text('Crash log (optional)', style: AppTypography.titleSm),
                      IconButton(
                        onPressed: () {
                          final logText = bug.crashLog.trim().isNotEmpty
                              ? bug.crashLog
                              : 'Stack trace: available when READ_LOGS is granted via adb';
                          Clipboard.setData(
                            ClipboardData(text: logText),
                          );
                          Get.snackbar(
                            'Copied',
                            'Crash log copied.',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        },
                        icon: const Icon(Icons.content_copy, size: 18),
                      ),
                    ],
                  ),
                  Text(
                    bug.crashLog.trim().isNotEmpty
                        ? bug.crashLog
                        : 'Stack trace: available when READ_LOGS is granted (adb shell pm grant com.smoothoperator.testpilot android.permission.READ_LOGS)',
                    style: AppTypography.monoSm,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Device', style: AppTypography.titleSm),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${bug.deviceName} • ${bug.androidVersion} • App ${bug.appVersion}',
                    style: AppTypography.monoSm,
                  ),
                  Text(
                    'Free memory ${bug.freeMemory} • Temp ${bug.temperature} • Battery ${bug.battery}',
                    style: AppTypography.monoSm,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Status', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <({BugStatus status, String label})>[
                (status: BugStatus.open, label: 'Open'),
                (status: BugStatus.fixed, label: 'Fixed'),
                (status: BugStatus.notABug, label: 'Not a bug'),
              ].map((entry) {
                final selected = bug.status == entry.status;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      label: Text(entry.label),
                      selected: selected,
                      onSelected: (_) =>
                          state.updateBugStatus(bug.id, entry.status),
                      selectedColor: AppColors.yellow500,
                      labelStyle: AppTypography.labelMd.copyWith(
                        color: selected
                            ? AppColors.textOnYellow
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );
    });
  }
}
