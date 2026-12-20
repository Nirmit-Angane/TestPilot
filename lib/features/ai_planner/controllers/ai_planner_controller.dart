import 'package:get/get.dart';

import '../../../core/models/qa_models.dart';
import '../../../core/services/storage_service.dart';
import '../services/ai_provider.dart';
import '../services/groq_ai_provider.dart';
import '../services/on_device_ai_provider.dart';
import '../services/scenario_generator.dart';
import '../services/test_case_generator.dart';

/// Coordinates AI/rule-based test plan generation and user editing before run.
class AiPlannerController extends GetxController {
  AiPlannerController({
    AIProvider? aiProvider,
    this.testCaseGenerator = const TestCaseGenerator(),
  }) : _scenarioGenerator = ScenarioGenerator(
          aiProvider:
              aiProvider ??
              CompositePlannerAIProvider(
                onDeviceProvider: OnDeviceAiProvider(),
                cloudFallbackProvider: GroqAiProvider(
                  storageService: Get.isRegistered<StorageService>()
                      ? Get.find<StorageService>()
                      : null,
                ),
              ),
        );

  final ScenarioGenerator _scenarioGenerator;
  final TestCaseGenerator testCaseGenerator;

  final RxBool isGenerating = false.obs;
  final RxBool usedRuleBasedFallback = true.obs;
  final RxnString diagnosticNote = RxnString();
  final RxnString providerName = RxnString();
  final RxList<TestScenario> scenarios = <TestScenario>[].obs;

  Future<void> generatePlan({
    required String objective,
    required List<TestCategory> categories,
    String additionalInstructions = '',
  }) async {
    isGenerating.value = true;
    try {
      final result = await _scenarioGenerator.generate(
        objective: objective,
        categories: categories,
        additionalInstructions: additionalInstructions,
      );
      usedRuleBasedFallback.value = result.usedRuleBasedFallback;
      diagnosticNote.value = result.diagnosticNote;
      providerName.value = result.providerName;
      scenarios.assignAll(
        testCaseGenerator.populateTestCases(result.scenarios),
      );
    } finally {
      isGenerating.value = false;
    }
  }

  void removeScenario(String scenarioId) {
    scenarios.removeWhere((TestScenario s) => s.id == scenarioId);
  }

  void addCustomScenario({
    required String name,
    required String action,
    required String expected,
  }) {
    final id = 'sc_manual_${DateTime.now().millisecondsSinceEpoch}';
    final scenario = TestScenario(
      id: id,
      name: name,
      priority: 'medium',
      source: 'rule_based',
      steps: <PlannedStep>[PlannedStep(action: action, expected: expected)],
    );
    scenarios.add(
      testCaseGenerator.populateTestCases(<TestScenario>[scenario]).first,
    );
  }
}
