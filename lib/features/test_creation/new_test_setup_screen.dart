import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../core/services/testpilot_state_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_inputs.dart';
import '../../shared/widgets/tp_scaffold.dart';
import 'test_creation_sheets.dart';

/// 23._new_test_setup — Configure goal, step budget, safety guardrails, and rules.
class NewTestSetupScreen extends StatefulWidget {
  const NewTestSetupScreen({super.key});

  @override
  State<NewTestSetupScreen> createState() => _NewTestSetupScreenState();
}

class _NewTestSetupScreenState extends State<NewTestSetupScreen> {
  late final TextEditingController _goalCtrl;

  @override
  void initState() {
    super.initState();
    final state = Get.find<TestPilotStateService>();
    _goalCtrl = TextEditingController(text: state.goalText.value);
  }

  @override
  void dispose() {
    _goalCtrl.dispose();
    super.dispose();
  }

  Future<void> _addNeverTapWord(TestPilotStateService state) async {
    final wordCtrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Add never-tap word'),
          content: TpTextField(
            controller: wordCtrl,
            hintText: 'e.g. Subscribe',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(wordCtrl.text.trim()),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    if (added != null && added.isNotEmpty) {
      if (!state.neverTapWords.contains(added)) {
        state.neverTapWords.add(added);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return Obx(() {
      final app = state.selectedApp.value;
      final followGoal = state.followGoalMode.value;
      final budget = state.stepBudget.value;
      final modeSummary = followGoal ? 'Goal mode' : 'Explore mode';
      final acctSummary = state.testAccount.value.isConfigured
          ? 'test account added'
          : 'no test account';

      return TpScaffold(
        showBack: true,
        title: 'New test',
        bottomBar: TpBottomActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${app.name} — $modeSummary, $budget steps, $acctSummary',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TpPrimaryButton(
                label: 'Start test',
                onPressed: () {
                  if (followGoal && _goalCtrl.text.trim().isEmpty) {
                    Get.snackbar(
                      'Goal required',
                      'Describe what to test or switch to Explore everything.',
                      snackPosition: SnackPosition.BOTTOM,
                    );
                    return;
                  }
                  state.goalText.value = _goalCtrl.text.trim();
                  showReadyToStartSheet(context);
                },
              ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            TpCard(
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.shopping_bag_outlined,
                    color: AppColors.yellow500,
                    size: 28,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${app.name} ${app.version}${app.isDebug ? ' (debug)' : ''}',
                          style: AppTypography.titleSm,
                        ),
                        Text(app.packageName, style: AppTypography.monoSm),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Get.toNamed<void>(AppRoutes.chooseApp),
                    child: Text(
                      'Change',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.yellow500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('What should it test?', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: _ModeChoiceTile(
                    label: 'Explore everything',
                    selected: !followGoal,
                    onTap: () => state.followGoalMode.value = false,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _ModeChoiceTile(
                    label: 'Follow a goal',
                    selected: followGoal,
                    onTap: () => state.followGoalMode.value = true,
                  ),
                ),
              ],
            ),
            if (followGoal) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpTextField(
                controller: _goalCtrl,
                label: 'Describe what to test',
                hintText: 'Sign up, then add something to the cart',
                maxLines: 2,
                onChanged: (String v) => state.goalText.value = v,
                suffixWidget: IconButton(
                  onPressed: () async {
                    final spoken = await showVoiceGoalSheet(context);
                    if (spoken != null && spoken.isNotEmpty) {
                      _goalCtrl.text = spoken;
                      state.goalText.value = spoken;
                    }
                  },
                  icon: const Icon(Icons.mic, color: AppColors.yellow500),
                  tooltip: 'Voice goal',
                ),
              ),
              const SizedBox(height: 6),
              Text('Plain words are fine.', style: AppTypography.caption),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text('How long', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <int>[50, 150, 400].map((int steps) {
                final label = switch (steps) {
                  50 => 'Quick (50)',
                  150 => 'Standard (150)',
                  _ => 'Deep (400)',
                };
                final selected = budget == steps;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: steps == 400 ? 0 : AppSpacing.sm,
                    ),
                    child: _ModeChoiceTile(
                      label: label,
                      selected: selected,
                      onTap: () => state.stepBudget.value = steps,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            Text(
              budget == 50
                  ? 'Quick takes about 4 minutes.'
                  : (budget == 150
                      ? 'Standard takes about 11 minutes.'
                      : 'Deep takes about 25 minutes.'),
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.xl),
            TpCard(
              onTap: () => Get.toNamed<void>(AppRoutes.testAccount),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.lock_outline, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Test account', style: AppTypography.labelLg),
                        Text(
                          state.testAccount.value.isConfigured
                              ? state.testAccount.value.emailOrUsername
                              : 'Not added',
                          style: AppTypography.monoSm,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TpCard(
              onTap: () => Get.toNamed<void>(AppRoutes.aboutApp),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.info_outline, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'About the app and expectations',
                          style: AppTypography.labelLg,
                        ),
                        Text(
                          '${state.expectations.length} rules',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Never tap', style: AppTypography.titleSm),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                ...state.neverTapWords.map((String word) {
                  return InputChip(
                    label: Text(word, style: AppTypography.labelMd),
                    onDeleted: () => state.neverTapWords.remove(word),
                    deleteIconColor: AppColors.textSecondary,
                    backgroundColor: AppColors.surface2,
                    side: const BorderSide(color: AppColors.outline),
                  );
                }),
                ActionChip(
                  label: Text(
                    '+ Add word',
                    style: AppTypography.labelMd.copyWith(
                      color: AppColors.yellow500,
                    ),
                  ),
                  backgroundColor: AppColors.surface2,
                  side: const BorderSide(color: AppColors.outline),
                  onPressed: () => _addNeverTapWord(state),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'TestPilot will never tap buttons with these words.',
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.lg),
            TpCard(
              child: Column(
                children: <Widget>[
                  SwitchListTile(
                    value: state.tryTrickyInputs.value,
                    onChanged: (bool v) => state.tryTrickyInputs.value = v,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Try tricky inputs',
                      style: AppTypography.labelLg,
                    ),
                    subtitle: Text(
                      'Empty fields, very long text, emoji, wrong formats.',
                      style: AppTypography.caption,
                    ),
                  ),
                  const Divider(),
                  SwitchListTile(
                    value: state.rotationTest.value,
                    onChanged: (bool v) => state.rotationTest.value = v,
                    contentPadding: EdgeInsets.zero,
                    title: Row(
                      children: <Widget>[
                        Text('Rotation test', style: AppTypography.labelLg),
                        const SizedBox(width: AppSpacing.sm),
                        const TpStatusBadge(
                          label: 'Needs permission',
                          color: AppColors.warning,
                          showDot: false,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ModeChoiceTile extends StatelessWidget {
  const _ModeChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : AppColors.surface2,
          borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
          border: Border.all(
            color: selected ? AppColors.yellow500 : AppColors.outline,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.labelMd.copyWith(
            color: selected ? AppColors.yellow500 : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
