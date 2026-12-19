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
import '../../shared/widgets/tp_scaffold.dart';

/// 25._about_the_app — Describe the target app and developer expectations.
class AboutTheAppScreen extends StatefulWidget {
  const AboutTheAppScreen({super.key});

  @override
  State<AboutTheAppScreen> createState() => _AboutTheAppScreenState();
}

class _AboutTheAppScreenState extends State<AboutTheAppScreen> {
  late final TextEditingController _descCtrl;
  late final List<AppExpectation> _rules;

  @override
  void initState() {
    super.initState();
    final state = Get.find<TestPilotStateService>();
    _descCtrl = TextEditingController(text: state.appDescription.value);
    _rules = List<AppExpectation>.from(state.expectations);
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _addRuleDialog() async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Add expectation'),
          content: TpTextField(
            controller: ctrl,
            hintText: 'One rule per line',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    if (text != null && text.isNotEmpty) {
      setState(() {
        _rules.add(
          AppExpectation(
            id: 'exp_${DateTime.now().millisecondsSinceEpoch}',
            text: text,
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = Get.find<TestPilotStateService>();

    return TpScaffold(
      showBack: true,
      title: 'About the app',
      bottomBar: TpBottomActionBar(
        child: TpPrimaryButton(
          label: 'Save',
          onPressed: () {
            state.appDescription.value = _descCtrl.text.trim();
            state.expectations.assignAll(_rules);
            Get.back<void>();
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.margin),
        children: <Widget>[
          TpTextField(
            controller: _descCtrl,
            label: 'What does the app do?',
            maxLines: 3,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Expectations', style: AppTypography.titleSm),
          const SizedBox(height: 4),
          Text(
            'Write rules TestPilot should check. One per line.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          ..._rules.asMap().entries.map((MapEntry<int, AppExpectation> entry) {
            final idx = entry.key;
            final rule = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: TpCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    Checkbox(
                      value: rule.isEnabled,
                      activeColor: AppColors.yellow500,
                      checkColor: AppColors.textOnYellow,
                      onChanged: (bool? v) {
                        setState(() {
                          _rules[idx] = rule.copyWith(isEnabled: v ?? true);
                        });
                      },
                    ),
                    Expanded(
                      child: Text(
                        rule.text,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _rules.removeAt(idx)),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.sm),
          TpSecondaryButton(
            label: '+ Add expectation',
            onPressed: _addRuleDialog,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Tap to add a suggestion', style: AppTypography.caption),
          const SizedBox(height: AppSpacing.sm),
          ActionChip(
            label: const Text('+ Continue stays disabled until the form is filled'),
            backgroundColor: AppColors.surface2,
            side: const BorderSide(color: AppColors.outline),
            onPressed: () {
              const suggestion =
                  'Continue stays disabled until the form is filled';
              if (_rules.every((AppExpectation r) => r.text != suggestion)) {
                setState(() {
                  _rules.add(
                    const AppExpectation(
                      id: 'exp_sugg',
                      text: suggestion,
                    ),
                  );
                });
              }
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const TpAiChip(),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    "TestPilot's AI decides where each rule applies. Results show as Passed, Failed or Not reached.",
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
