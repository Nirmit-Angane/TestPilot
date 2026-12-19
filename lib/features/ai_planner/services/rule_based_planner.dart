import '../../../core/models/qa_models.dart';
import 'test_instruction_parser.dart';

/// Deterministic rule-based test planner used when no on-device AI model is
/// available or when AI output fails validation.
class RuleBasedPlanner {
  const RuleBasedPlanner();

  List<TestScenario> generateScenarios(ParsedTestInstruction parsed) {
    final scenarios = <TestScenario>[];
    var idx = 0;

    for (final flow in parsed.detectedFlows) {
      if (flow == 'Login') {
        scenarios.add(
          TestScenario(
            id: 'sc_rule_${idx++}',
            name: 'Valid login',
            priority: 'high',
            source: 'rule_based',
            steps: const <PlannedStep>[
              PlannedStep(
                action: 'Enter valid email',
                expected: 'Email field accepts input',
              ),
              PlannedStep(
                action: 'Enter valid password',
                expected: 'Password field accepts input',
              ),
              PlannedStep(
                action: 'Tap Login',
                expected: 'Dashboard opens',
              ),
            ],
          ),
        );
        if (parsed.includeInvalidInputs) {
          scenarios.add(
            TestScenario(
              id: 'sc_rule_${idx++}',
              name: 'Invalid login',
              priority: 'high',
              source: 'rule_based',
              steps: const <PlannedStep>[
                PlannedStep(
                  action: 'Enter invalid credentials',
                  expected: 'Application displays an appropriate error',
                ),
              ],
            ),
          );
        }
      } else if (flow == 'Sign up') {
        scenarios.add(
          TestScenario(
            id: 'sc_rule_${idx++}',
            name: 'Sign up validation',
            priority: 'high',
            source: 'rule_based',
            steps: <PlannedStep>[
              const PlannedStep(
                action: 'Open Sign up screen',
                expected: 'Registration form is visible',
              ),
              if (parsed.includeEmptyInputs)
                const PlannedStep(
                  action: 'Submit empty registration form',
                  expected: 'Required field validation messages appear',
                ),
              if (parsed.includeLongText)
                const PlannedStep(
                  action: 'Enter 70-character name in Full name',
                  expected: 'Field enforces max length without crashing',
                ),
            ],
          ),
        );
      } else if (flow == 'Checkout validation') {
        scenarios.add(
          TestScenario(
            id: 'sc_rule_${idx++}',
            name: 'Checkout summary check (no real payment)',
            priority: 'medium',
            source: 'rule_based',
            steps: const <PlannedStep>[
              PlannedStep(
                action: 'Open Checkout summary screen',
                expected: 'Order summary and address fields render cleanly',
              ),
              PlannedStep(
                action: 'Verify back navigation from Checkout',
                expected: 'Returns cleanly to Cart without losing items',
              ),
            ],
          ),
        );
      } else {
        scenarios.add(
          TestScenario(
            id: 'sc_rule_${idx++}',
            name: flow,
            priority: 'medium',
            source: 'rule_based',
            steps: <PlannedStep>[
              PlannedStep(
                action: 'Navigate to $flow',
                expected: '$flow screen loads without errors',
              ),
              const PlannedStep(
                action: 'Interact with primary visible controls',
                expected: 'Controls respond and update UI state',
              ),
            ],
          ),
        );
      }
    }

    if (parsed.categories.contains(TestCategory.accessibility)) {
      scenarios.add(
        TestScenario(
          id: 'sc_rule_${idx++}',
          name: 'Accessibility baseline check',
          priority: 'low',
          source: 'rule_based',
          steps: const <PlannedStep>[
            PlannedStep(
              action: 'Inspect interactive controls for content descriptions',
              expected: 'Buttons and inputs expose accessible labels',
            ),
          ],
        ),
      );
    }

    return scenarios;
  }
}
