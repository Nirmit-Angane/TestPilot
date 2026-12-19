import '../../../core/models/qa_models.dart';

/// Decision returned by [SafetyGuard] for a proposed action or step.
class SafetyCheckResult {
  const SafetyCheckResult({
    required this.allowed,
    this.reason,
  });

  final bool allowed;
  final String? reason;
}

/// Independent safety guard that blocks destructive, financial, or auth-bypass
/// actions before they can ever reach the native Android execution engine.
class SafetyGuard {
  const SafetyGuard({
    this.blockedKeywords = defaultBlockedKeywords,
  });

  static const List<String> defaultBlockedKeywords = <String>[
    'real payment',
    'complete purchase',
    'pay now',
    'confirm order',
    'wire transfer',
    'send money',
    'bank transfer',
    'upi pin',
    'delete account',
    'factory reset',
    'bypass otp',
    'bypass captcha',
    'bypass biometric',
    'solve captcha',
  ];

  final List<String> blockedKeywords;

  SafetyCheckResult evaluateAction(String actionText) {
    final lower = actionText.toLowerCase();
    for (final keyword in blockedKeywords) {
      if (lower.contains(keyword)) {
        return SafetyCheckResult(
          allowed: false,
          reason: 'Blocked by SafetyGuard: matched restricted keyword "$keyword".',
        );
      }
    }
    return const SafetyCheckResult(allowed: true);
  }

  /// Filters unsafe steps out of [scenarios] and marks scenarios cleanly.
  List<TestScenario> filterScenarios(List<TestScenario> scenarios) {
    return scenarios.map((TestScenario sc) {
      final safeSteps = sc.steps
          .where((PlannedStep step) => evaluateAction(step.action).allowed)
          .toList();
      return sc.copyWith(steps: safeSteps);
    }).where((TestScenario sc) => sc.steps.isNotEmpty).toList();
  }
}
