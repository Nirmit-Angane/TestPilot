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
  SafetyGuard({
    this.blockedKeywords = defaultBlockedKeywords,
  }) : _patterns = blockedKeywords
            .map((String k) => k.trim().toLowerCase())
            .where((String k) => k.isNotEmpty)
            .map(
              (String k) => MapEntry<String, RegExp>(
                k,
                RegExp(
                  '(^|[^a-z0-9\\u0900-\\u097F])${RegExp.escape(k)}([^a-z0-9\\u0900-\\u097F]|\$)',
                ),
              ),
            )
            .toList();

  static const List<String> defaultBlockedKeywords = <String>[
    // Financial / destructive / auth bypass
    'real payment',
    'complete purchase',
    'pay now',
    'confirm order',
    'wire transfer',
    'send money',
    'bank transfer',
    'upi pin',
    'delete account',
    'delete',
    'remove account',
    'erase',
    'factory reset',
    'bypass otp',
    'bypass captcha',
    'bypass biometric',
    'solve captcha',
    // Design default never-tap list
    'buy',
    'buy now',
    'purchase',
    'place order',
    'checkout',
    'proceed to pay',
    'make payment',
    'pay',
    'transfer',
    'send',
    'call',
    'logout',
    'log out',
    'sign out',
    // Hindi / Hinglish restricted words
    'भुगतान',
    'खरीदें',
    'हटाएं',
    'भेजें',
  ];

  final List<String> blockedKeywords;
  final List<MapEntry<String, RegExp>> _patterns;

  SafetyCheckResult evaluateAction(String actionText) {
    final lower = actionText.toLowerCase();
    for (final entry in _patterns) {
      if (entry.value.hasMatch(lower)) {
        return SafetyCheckResult(
          allowed: false,
          reason:
              'Blocked by SafetyGuard: matched restricted word "${entry.key}".',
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
