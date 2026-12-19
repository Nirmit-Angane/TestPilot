import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/features/ai_planner/services/ai_provider.dart';
import 'package:testpilot/features/ai_planner/services/scenario_generator.dart';
import 'package:testpilot/features/ai_planner/services/test_instruction_parser.dart';
import 'package:testpilot/features/ai_planner/validators/output_validator.dart';
import 'package:testpilot/features/ai_planner/validators/safety_guard.dart';

class _FakeAiProvider implements AIProvider {
  _FakeAiProvider(this._responses);
  final List<String> _responses;
  int calls = 0;

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final idx = calls < _responses.length ? calls : _responses.length - 1;
    calls++;
    return AIResponse(
      rawText: _responses[idx],
      providerName: 'fake-on-device',
      isAvailable: true,
    );
  }
}

void main() {
  group('AI Test Planner', () {
    test('TestInstructionParser detects login and edge-case hints', () {
      const parser = TestInstructionParser();
      final parsed = parser.parse(
        objective: 'Test login with invalid email and empty inputs',
        categories: const <TestCategory>[TestCategory.functional],
      );
      expect(parsed.detectedFlows, contains('Login'));
      expect(parsed.includeInvalidInputs, isTrue);
      expect(parsed.includeEmptyInputs, isTrue);
    });

    test('OutputValidator validates structured JSON and rejects malformed JSON', () {
      const validator = OutputValidator();
      const validJson = '''
      {
        "objective": "Validate login functionality",
        "scenarios": [
          {
            "name": "Valid login",
            "priority": "high",
            "steps": [
              {"action": "Enter valid email", "expected": "Email field accepts input"}
            ]
          }
        ]
      }
      ''';

      final parsed = validator.validateJson(validJson);
      expect(parsed.objective, equals('Validate login functionality'));
      expect(parsed.scenarios, hasLength(1));
      expect(parsed.scenarios.first.steps.first.action, equals('Enter valid email'));

      expect(() => validator.validateJson('not json'), throwsFormatException);
    });

    test('SafetyGuard blocks financial and OTP-bypass actions', () {
      const guard = SafetyGuard();
      expect(guard.evaluateAction('Tap Continue').allowed, isTrue);
      expect(guard.evaluateAction('Complete purchase via real payment').allowed, isFalse);
      expect(guard.evaluateAction('Attempt to bypass OTP screen').allowed, isFalse);
    });

    test('ScenarioGenerator retries once on invalid JSON then falls back to RuleBasedPlanner', () async {
      final failingProvider = _FakeAiProvider(<String>['{bad', '{still bad']);
      final generator = ScenarioGenerator(aiProvider: failingProvider);

      final result = await generator.generate(
        objective: 'Test login with valid and invalid credentials',
        categories: const <TestCategory>[
          TestCategory.functional,
          TestCategory.inputValidation,
        ],
      );

      expect(failingProvider.calls, equals(2));
      expect(result.usedRuleBasedFallback, isTrue);
      expect(result.scenarios, isNotEmpty);
      expect(result.scenarios.first.source, equals('rule_based'));
    });

    test('ScenarioGenerator uses AI plan when valid JSON is returned', () async {
      final goodProvider = _FakeAiProvider(<String>[
        '{"objective":"Test login","scenarios":[{"name":"Valid login","priority":"high","steps":[{"action":"Enter email","expected":"Accepted"}]}]}',
      ]);
      final generator = ScenarioGenerator(aiProvider: goodProvider);

      final result = await generator.generate(
        objective: 'Test login',
        categories: const <TestCategory>[TestCategory.functional],
      );

      expect(goodProvider.calls, equals(1));
      expect(result.usedRuleBasedFallback, isFalse);
      expect(result.scenarios.first.source, equals('ai'));
    });
  });
}
