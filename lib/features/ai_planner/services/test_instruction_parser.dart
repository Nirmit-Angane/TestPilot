import '../../../core/models/qa_models.dart';

/// Parsed structured intent extracted from a tester's natural-language prompt.
class ParsedTestInstruction {
  const ParsedTestInstruction({
    required this.normalizedObjective,
    required this.detectedFlows,
    required this.includeInvalidInputs,
    required this.includeLongText,
    required this.includeEmptyInputs,
    required this.categories,
  });

  final String normalizedObjective;
  final List<String> detectedFlows;
  final bool includeInvalidInputs;
  final bool includeLongText;
  final bool includeEmptyInputs;
  final List<TestCategory> categories;
}

/// Extracts actionable QA flows and edge-case hints from natural language.
class TestInstructionParser {
  const TestInstructionParser();

  static const Map<String, String> _flowKeywords = <String, String>{
    'signup': 'Sign up',
    'sign up': 'Sign up',
    'register': 'Sign up',
    'login': 'Login',
    'log in': 'Login',
    'signin': 'Login',
    'search': 'Product search',
    'cart': 'Add to cart',
    'checkout': 'Checkout validation',
    'profile': 'Profile',
    'settings': 'Settings',
    'onboarding': 'Onboarding',
    'filter': 'Filtering',
    'sort': 'Sorting',
    'form': 'Form submission',
  };

  ParsedTestInstruction parse({
    required String objective,
    required List<TestCategory> categories,
    String additionalInstructions = '',
  }) {
    final combined = '$objective $additionalInstructions'.toLowerCase();
    final flows = <String>[];

    for (final entry in _flowKeywords.entries) {
      if (combined.contains(entry.key) && !flows.contains(entry.value)) {
        flows.add(entry.value);
      }
    }

    if (flows.isEmpty) {
      flows.add('Core navigation & primary flow');
    }

    return ParsedTestInstruction(
      normalizedObjective: objective.trim(),
      detectedFlows: flows,
      includeInvalidInputs:
          combined.contains('invalid') ||
          categories.contains(TestCategory.inputValidation),
      includeLongText:
          combined.contains('long text') ||
          combined.contains('overflow') ||
          categories.contains(TestCategory.inputValidation),
      includeEmptyInputs:
          combined.contains('empty') ||
          categories.contains(TestCategory.inputValidation),
      categories: categories,
    );
  }
}
