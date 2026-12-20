import 'dart:convert';

import '../../../core/models/qa_models.dart';

/// Validated structured output parsed from an [AIProvider] JSON response.
class ValidatedPlanOutput {
  const ValidatedPlanOutput({
    required this.objective,
    required this.scenarios,
  });

  final String objective;
  final List<TestScenario> scenarios;
}

/// Validates AI-generated JSON test plans before any execution or preview.
class OutputValidator {
  const OutputValidator();

  static const Set<String> _allowedPriorities = <String>{
    'high',
    'medium',
    'low',
  };

  /// Parses and validates [rawJson]. Throws [FormatException] when invalid.
  ValidatedPlanOutput validateJson(
    String rawJson, {
    String source = 'ai',
  }) {
    final cleaned = _stripMarkdownFences(rawJson).trim();
    if (cleaned.isEmpty) {
      throw const FormatException('AI output is empty.');
    }

    final decoded = jsonDecode(cleaned);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Top-level JSON must be an object.');
    }

    final objective = decoded['objective']?.toString().trim() ?? '';
    if (objective.isEmpty) {
      throw const FormatException('Missing non-empty "objective" field.');
    }

    final rawScenarios = decoded['scenarios'];
    if (rawScenarios is! List<dynamic> || rawScenarios.isEmpty) {
      throw const FormatException('Missing non-empty "scenarios" array.');
    }

    final scenarios = <TestScenario>[];
    for (var i = 0; i < rawScenarios.length; i++) {
      final item = rawScenarios[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('Scenario at index $i is not an object.');
      }
      final name = item['name']?.toString().trim() ?? '';
      if (name.isEmpty) {
        throw FormatException('Scenario at index $i has empty name.');
      }
      final priority =
          (item['priority']?.toString().toLowerCase() ?? 'medium').trim();
      final normalizedPriority =
          _allowedPriorities.contains(priority) ? priority : 'medium';

      final rawSteps = item['steps'];
      if (rawSteps is! List<dynamic> || rawSteps.isEmpty) {
        throw FormatException('Scenario "$name" has no steps.');
      }

      final steps = <PlannedStep>[];
      for (var j = 0; j < rawSteps.length; j++) {
        final stepObj = rawSteps[j];
        if (stepObj is! Map<String, dynamic>) {
          throw FormatException('Step $j in "$name" is not an object.');
        }
        final action = stepObj['action']?.toString().trim() ?? '';
        final expected = stepObj['expected']?.toString().trim() ?? '';
        if (action.isEmpty || expected.isEmpty) {
          throw FormatException(
            'Step $j in "$name" must include non-empty "action" and "expected".',
          );
        }
        steps.add(
          PlannedStep(
            action: action,
            expected: expected,
            targetHint: stepObj['targetHint']?.toString(),
          ),
        );
      }

      scenarios.add(
        TestScenario(
          id: 'sc_${source}_$i',
          name: name,
          priority: normalizedPriority,
          source: source,
          steps: steps,
        ),
      );
    }

    return ValidatedPlanOutput(objective: objective, scenarios: scenarios);
  }

  String _stripMarkdownFences(String input) {
    var text = input.trim();
    if (text.startsWith('```')) {
      final lines = text.split('\n');
      if (lines.length >= 2 && lines.last.trim().startsWith('```')) {
        text = lines.sublist(1, lines.length - 1).join('\n').trim();
      }
    }
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return text.substring(start, end + 1);
    }
    return text;
  }
}
