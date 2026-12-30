import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';

/// 52._file_on_github_sheet and 53._file_on_github_filed.
Future<void> showFileOnGithubSheet(BuildContext context, {BugFinding? bug}) {
  final state = Get.find<TestPilotStateService>();
  final titleCtrl = TextEditingController(
    text: bug?.title ?? 'Crash on a 70-letter name in Create account',
  );
  var includeVideo = true;
  var includeScreenshots = true;
  var showFullIssue = false;
  int? filedIssueNumber;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) {
      return StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setSheetState) {
          if (filedIssueNumber != null) {
            // 53._file_on_github_filed
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.margin,
                  AppSpacing.xl,
                  AppSpacing.margin,
                  AppSpacing.xl,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.check_circle,
                      color: AppColors.success,
                      size: 52,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Filed as #$filedIssueNumber',
                      style: AppTypography.titleLg,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      state.selectedGithubRepo.value,
                      style: AppTypography.monoMd,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Video clip, reproduction steps, and crash log are attached to the issue.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    TpSecondaryButton(
                      label: 'View on GitHub',
                      icon: Icons.open_in_new,
                      onPressed: () {
                        Get.snackbar(
                          'GitHub Issue #$filedIssueNumber',
                          'Saved in ${state.selectedGithubRepo.value} (local preview).',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TpPrimaryButton(
                      label: 'Done',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
            );
          }

          // 52._file_on_github_sheet
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.margin,
                AppSpacing.lg,
                AppSpacing.margin,
                MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('File on GitHub', style: AppTypography.titleMd),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: state.selectedGithubRepo.value,
                    dropdownColor: AppColors.surface3,
                    items: state.githubRepos
                        .map(
                          (String r) => DropdownMenuItem<String>(
                            value: r,
                            child: Text(r, style: AppTypography.monoMd),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) {
                      if (v != null) {
                        state.selectedGithubRepo.value = v;
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TpTextField(
                    controller: titleCtrl,
                    label: 'Issue title',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: const <Widget>[
                      TpStatusBadge(
                        label: 'bug',
                        color: AppColors.sevCritical,
                        showDot: false,
                      ),
                      TpStatusBadge(
                        label: 'testpilot',
                        color: AppColors.yellow500,
                        showDot: false,
                      ),
                      TpStatusBadge(
                        label: 'critical',
                        color: AppColors.sevHigh,
                        showDot: false,
                      ),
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
                      border: Border.all(color: AppColors.outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          showFullIssue
                              ? '## Steps to reproduce\n1. Open BuggyShop\n2. Log in with test account\n3. Tap Create account\n4. Type 70-letter name\n5. Tap Continue'
                              : '## Steps to reproduce\n1. Open BuggyShop\n2. Log in with test account...',
                          style: AppTypography.monoSm,
                        ),
                        TextButton(
                          onPressed: () =>
                              setSheetState(() => showFullIssue = !showFullIssue),
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          child: Text(
                            showFullIssue ? 'Hide full issue' : 'Show full issue',
                          ),
                        ),
                      ],
                    ),
                  ),
                  CheckboxListTile(
                    value: includeVideo,
                    onChanged: (bool? v) =>
                        setSheetState(() => includeVideo = v ?? true),
                    contentPadding: EdgeInsets.zero,
                    title: Text('Video (${bug?.videoDuration ?? '0:13'})'),
                  ),
                  CheckboxListTile(
                    value: includeScreenshots,
                    onChanged: (bool? v) =>
                        setSheetState(() => includeScreenshots = v ?? true),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('2 screenshots'),
                  ),
                  const TpPrivacyNote(
                    message:
                        'Your test email and password are hidden in the text. Screenshots and videos can still show them.',
                    backgroundColor: AppColors.surface2,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TpPrimaryButton(
                    label: 'File issue',
                    onPressed: () {
                      final num = bug != null
                          ? state.fileBugOnGithub(bug.id)
                          : state.nextGithubIssueNumber.value++;
                      setSheetState(() => filedIssueNumber = num);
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
