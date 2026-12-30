import '../../core/models/qa_models.dart';

/// Hides the test account and API keys before anything is persisted, shown in
/// a report, or sent to a model. Screenshots and videos are not covered.
class CredentialMasker {
  const CredentialMasker({
    this.secrets = const <String>[],
    this.identities = const <String>[],
  });

  /// Passwords and PINs: hidden wherever they appear.
  final List<String> secrets;

  /// Emails and usernames: hidden only as a whole value, so a username "test"
  /// does not hide "testing" or part of "test@example.com".
  final List<String> identities;

  static final RegExp _apiKeyPattern = RegExp(r'\b(gsk_|ghp_|sk-)[A-Za-z0-9_-]{12,}\b');

  String mask(String input) {
    if (input.isEmpty) return input;
    var masked = input.replaceAll(_apiKeyPattern, '[REDACTED_KEY]');
    for (final secret in secrets) {
      if (secret.length >= 3) {
        masked = masked.replaceAll(secret, '••••••');
      }
    }
    for (final identity in identities) {
      if (identity.length < 3) continue;
      masked = masked.replaceAll(
        RegExp(
          r'(?<![\p{L}\p{N}_]|[\p{L}\p{N}][.@+-])'
          '${RegExp.escape(identity)}'
          r'(?![\p{L}\p{N}_]|[.@+-][\p{L}\p{N}])',
          unicode: true,
          caseSensitive: !identity.contains('@'),
        ),
        '••••••',
      );
    }
    return masked;
  }

  List<String> maskAll(List<String> items) =>
      items.map(mask).toList(growable: false);

  TestStep step(TestStep s) => TestStep(
    id: s.id,
    sessionId: s.sessionId,
    stepNumber: s.stepNumber,
    action: mask(s.action),
    screenName: mask(s.screenName),
    status: s.status,
    timestampSeconds: s.timestampSeconds,
    detail: mask(s.detail),
    screenshotPath: s.screenshotPath,
  );

  BugReport bug(BugReport b) => BugReport(
    id: b.id,
    title: mask(b.title),
    description: mask(b.description),
    severity: b.severity,
    screenName: mask(b.screenName),
    reproductionSteps: maskAll(b.reproductionSteps),
    expectedResult: b.expectedResult,
    actualResult: mask(b.actualResult),
    confidence: b.confidence,
    verificationStatus: b.verificationStatus,
    screenshotPath: b.screenshotPath,
    videoTimestamp: b.videoTimestamp,
  );
}
