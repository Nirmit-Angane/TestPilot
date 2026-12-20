import '../../../core/models/qa_models.dart';
import '../validators/output_validator.dart';
import '../validators/safety_guard.dart';
import 'ai_provider.dart';
import 'rule_based_planner.dart';
import 'test_instruction_parser.dart';

/// Result of planning test scenarios from a natural-language objective.
class ScenarioGenerationResult {
  const ScenarioGenerationResult({
    required this.objective,
    required this.scenarios,
    required this.usedRuleBasedFallback,
    this.diagnosticNote,
    this.providerName,
  });

  final String objective;
  final List<TestScenario> scenarios;
  final bool usedRuleBasedFallback;
  final String? diagnosticNote;
  final String? providerName;
}

/// Generates validated, safety-filtered [TestScenario] lists via [AIProvider]
/// with single-retry JSON validation and deterministic [RuleBasedPlanner] fallback.
class ScenarioGenerator {
  ScenarioGenerator({
    required this.aiProvider,
    this.parser = const TestInstructionParser(),
    this.validator = const OutputValidator(),
    this.ruleBasedPlanner = const RuleBasedPlanner(),
    SafetyGuard? safetyGuard,
  }) : safetyGuard = safetyGuard ?? SafetyGuard();

  final AIProvider aiProvider;
  final TestInstructionParser parser;
  final OutputValidator validator;
  final RuleBasedPlanner ruleBasedPlanner;
  final SafetyGuard safetyGuard;

  static const String _systemPrompt =
      'You are TestPilot QA Planner. Respond strictly with JSON containing '
      '"objective" and "scenarios" (each with "name", "priority", and "steps" '
      'having "action" and "expected"). Never include real payments or OTP bypass.';

  Future<ScenarioGenerationResult> generate({
    required String objective,
    required List<TestCategory> categories,
    String additionalInstructions = '',
  }) async {
    final userPrompt = additionalInstructions.trim().isEmpty
        ? objective
        : '$objective\nAdditional instructions: $additionalInstructions';

    String? lastFailure;
    for (var attempt = 0; attempt < 2; attempt++) {
      final response = await aiProvider.generate(
        systemPrompt: _systemPrompt,
        userPrompt: userPrompt,
      );
      if (!response.isAvailable) {
        lastFailure = response.unavailableReason ??
            'No on-device AI model loaded; used rule-based planner.';
        break;
      }
      try {
        final validated = validator.validateJson(
          response.rawText,
          source: 'ai',
        );
        final safeScenarios = safetyGuard.filterScenarios(validated.scenarios);
        if (safeScenarios.isNotEmpty) {
          return ScenarioGenerationResult(
            objective: validated.objective,
            scenarios: safeScenarios,
            usedRuleBasedFallback: false,
            providerName: response.providerName,
          );
        }
        lastFailure = 'All AI scenarios were blocked by SafetyGuard.';
      } on FormatException catch (e) {
        lastFailure = 'AI JSON validation failed (attempt ${attempt + 1}): ${e.message}';
      }
    }

    final parsed = parser.parse(
      objective: objective,
      categories: categories,
      additionalInstructions: additionalInstructions,
    );
    final ruleScenarios = safetyGuard.filterScenarios(
      ruleBasedPlanner.generateScenarios(parsed),
    );
    return ScenarioGenerationResult(
      objective: parsed.normalizedObjective,
      scenarios: ruleScenarios,
      usedRuleBasedFallback: true,
      diagnosticNote: lastFailure,
    );
  }
}
