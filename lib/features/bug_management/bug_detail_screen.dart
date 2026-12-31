import 'dart:io';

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
import '../../shared/widgets/tp_snack.dart';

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
            // The bug's own clip, or nothing: never another run's recording.
            if (_hasVideo(bug.videoClipName))
              TpCard(
                onTap: () => Get.toNamed<void>(
                  AppRoutes.videoClip,
                  arguments: bug.videoClipName,
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.play_arrow,
                      color: AppColors.yellow500,
                      size: 28,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        'Play bug video',
                        style: AppTypography.labelLg,
                      ),
                    ),
                    const Icon(
                      Icons.fullscreen,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              )
            else
              TpCard(
                child: Text(
                  'No video for this bug',
                  style: AppTypography.bodyMd,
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
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                TpSeverityBadge(severity: bug.severity),
                Text(
                  'Step ${bug.stepNumber} — ${bug.screenName}',
                  style: AppTypography.monoSm,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(bug.title, style: AppTypography.titleLg),
            const SizedBox(height: AppSpacing.lg),
            if (bug.stepsToReproduce.isNotEmpty) ...<Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Steps to reproduce',
                      style: AppTypography.titleSm,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: bug.stepsToReproduce.join('\n')),
                      );
                      tpSnack(
                        'Copied',
                        'Steps copied to clipboard.',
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
            ],
            const SizedBox(height: AppSpacing.lg),
            TpCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (bug.expected.isNotEmpty) ...<Widget>[
                    Text('Expected', style: AppTypography.caption),
                    Text(
                      bug.expected,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                  if (bug.actual.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text('Actual', style: AppTypography.caption),
                    Text(
                      bug.actual,
                      style: AppTypography.bodyMd.copyWith(
                        color: AppColors.sevCritical,
                      ),
                    ),
                  ],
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
                    '${bug.androidVersion} • App ${bug.appVersion}',
                    style: AppTypography.monoSm,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Status', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            _StatusChips(
              selected: bug.status,
              onSelected: (BugStatus status) =>
                  state.updateBugStatus(bug.id, status),
            ),
          ],
        ),
      );
    });
  }
}

/// Three equal chips, or wrapped ones when a third is too narrow for a label.
class _StatusChips extends StatelessWidget {
  const _StatusChips({required this.selected, required this.onSelected});

  final BugStatus selected;
  final ValueChanged<BugStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final narrow =
            box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 300;
        final chips = <Widget>[
          for (final (BugStatus status, String label) in const <(
            BugStatus,
            String,
          )>[
            (BugStatus.open, 'Open'),
            (BugStatus.fixed, 'Fixed'),
            (BugStatus.notABug, 'Not a bug'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: selected == status,
              onSelected: (_) => onSelected(status),
              selectedColor: AppColors.yellow500,
              labelStyle: AppTypography.labelMd.copyWith(
                color: selected == status
                    ? AppColors.textOnYellow
                    : AppColors.textPrimary,
              ),
            ),
        ];
        if (narrow) return Wrap(spacing: AppSpacing.xs, children: chips);
        return Row(
          children: <Widget>[
            for (final chip in chips)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: chip,
                ),
              ),
          ],
        );
      },
    );
  }
}

bool _hasVideo(String path) {
  if (path.isEmpty) return false;
  final file = File(path);
  return file.existsSync() && file.lengthSync() > 0;
}
