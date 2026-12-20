import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/models/qa_models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/tp_badges.dart';
import '../../../shared/widgets/tp_buttons.dart';
import '../../../shared/widgets/tp_cards.dart';
import '../../../shared/widgets/tp_inputs.dart';
import '../../../shared/widgets/tp_scaffold.dart';
import '../../test_configuration/controllers/test_configuration_controller.dart';
import '../controllers/ai_planner_controller.dart';

/// Module C — Editable & reviewable AI / rule-based Test Plan Preview screen.
class AiTestPlanPreviewScreen extends StatefulWidget {
  const AiTestPlanPreviewScreen({super.key});

  @override
  State<AiTestPlanPreviewScreen> createState() =>
      _AiTestPlanPreviewScreenState();
}

class _AiTestPlanPreviewScreenState extends State<AiTestPlanPreviewScreen> {
  late final AiPlannerController _planner;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<AiPlannerController>()) {
      Get.put<AiPlannerController>(AiPlannerController());
    }
    _planner = Get.find<AiPlannerController>();

    if (Get.isRegistered<TestConfigurationController>()) {
      final cfg = Get.find<TestConfigurationController>();
      _planner.generatePlan(
        objective: cfg.objective.value,
        categories: cfg.selectedCategories.toList(),
        additionalInstructions: cfg.additionalInstructions.value,
      );
    }
  }

  Future<void> _addScenarioDialog() async {
    final nameCtrl = TextEditingController();
    final actionCtrl = TextEditingController();
    final expectedCtrl = TextEditingController();

    final added = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: const Text('Add scenario'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TpTextField(controller: nameCtrl, label: 'Scenario name'),
              const SizedBox(height: AppSpacing.sm),
              TpTextField(controller: actionCtrl, label: 'Step action'),
              const SizedBox(height: AppSpacing.sm),
              TpTextField(controller: expectedCtrl, label: 'Expected result'),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );

    if (added == true && nameCtrl.text.trim().isNotEmpty) {
      _planner.addCustomScenario(
        name: nameCtrl.text.trim(),
        action: actionCtrl.text.trim().isEmpty
            ? 'Verify screen state'
            : actionCtrl.text.trim(),
        expected: expectedCtrl.text.trim().isEmpty
            ? 'Screen behaves as expected'
            : expectedCtrl.text.trim(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return TpScaffold(
      showBack: true,
      title: 'Test plan preview',
      actions: <Widget>[
        IconButton(
          onPressed: _addScenarioDialog,
          icon: const Icon(Icons.add),
          tooltip: 'Add scenario',
        ),
      ],
      bottomBar: TpBottomActionBar(
        child: Obx(
          () => TpPrimaryButton(
            label: 'Start live session',
            icon: Icons.play_arrow_rounded,
            onPressed: _planner.scenarios.isEmpty
                ? null
                : () => Get.toNamed<void>(AppRoutes.liveMonitoring),
          ),
        ),
      ),
      body: Obx(() {
        if (_planner.isGenerating.value) {
          return const Center(child: CircularProgressIndicator());
        }

        final note = _planner.diagnosticNote.value;
        final fallback = _planner.usedRuleBasedFallback.value;
        final provider = _planner.providerName.value;

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.margin),
          children: <Widget>[
            Row(
              children: <Widget>[
                TpStatusBadge(
                  label: fallback
                      ? 'Rule-based fallback'
                      : (provider != null && provider.isNotEmpty
                          ? 'AI plan · $provider'
                          : 'AI-generated plan'),
                  color: fallback ? AppColors.info : AppColors.sevPossible,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${_planner.scenarios.length} scenarios',
                  style: AppTypography.monoSm,
                ),
              ],
            ),
            if (note != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(note, style: AppTypography.caption),
            ],
            const SizedBox(height: AppSpacing.md),
            ..._planner.scenarios.map((TestScenario sc) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TpCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(sc.name, style: AppTypography.titleSm),
                          ),
                          TpStatusBadge(
                            label: sc.source == 'ai' ? 'AI' : 'Rule',
                            color: sc.source == 'ai'
                                ? AppColors.sevPossible
                                : AppColors.info,
                            showDot: false,
                          ),
                          IconButton(
                            onPressed: () => _planner.removeScenario(sc.id),
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ...sc.steps.asMap().entries.map((e) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${e.key + 1}. ${e.value.action} → ${e.value.expected}',
                            style: AppTypography.monoSm,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      }),
    );
  }
}
