import '../../../core/models/qa_models.dart';
import '../perception/screen_model.dart';
import '../explorer/explorer.dart';

/// Automated bug detectors run after each step in [SessionLoop].
class OracleRunner {
  static const List<String> _errorKeywords = <String>[
    'exception',
    'crash',
    'fatal',
    'something went wrong',
    'unexpected error',
    'failed to',
    'unable to',
    '500',
    '404',
  ];

  List<BugReport> evaluate({
    required ScreenSnapshot? before,
    required ScreenSnapshot after,
    required ProposedAction? lastAction,
    required ActionResult? lastResult,
    required String targetPackage,
    required List<String> recentSteps,
    required Set<String> reportedFingerprints,
  }) {
    final findings = <BugReport>[];

    // 1. Crash dialog or unexpected exit from target app.
    final leftAppUnexpectedly =
        targetPackage.isNotEmpty &&
        before != null &&
        before.packageName == targetPackage &&
        after.packageName.isNotEmpty &&
        after.packageName != targetPackage &&
        !after.traits.hasDialog &&
        lastAction?.actionType != ExplorerActionType.global;

    if (after.traits.isCrashDialog || leftAppUnexpectedly) {
      final fingerprint = 'crash:${before?.title ?? after.title}';
      if (reportedFingerprints.add(fingerprint)) {
        findings.add(
          BugReport(
            id: 'bug_${DateTime.now().millisecondsSinceEpoch}_${findings.length}',
            title: 'App crash on ${before?.title ?? after.title}',
            description: after.traits.isCrashDialog
                ? 'Android system crash dialog appeared after ${lastAction?.description ?? 'navigation'}.'
                : 'Target app left foreground unexpectedly (${after.packageName}) after ${lastAction?.description ?? 'action'}.',
            severity: 'Critical',
            screenName: before?.title ?? after.title,
            reproductionSteps: List<String>.from(recentSteps),
            expectedResult: 'Application remains responsive and completes the action.',
            actualResult: after.traits.isCrashDialog
                ? 'System crash dialog displayed.'
                : 'Process exited foreground to ${after.packageName}.',
            confidence: after.traits.isCrashDialog ? 0.98 : 0.85,
            verificationStatus: VerificationStatus.confirmedFailure.label,
          ),
        );
      }
    }

    // 2. ANR dialog.
    if (after.traits.isAnrDialog) {
      final fingerprint = 'anr:${before?.title ?? after.title}';
      if (reportedFingerprints.add(fingerprint)) {
        findings.add(
          BugReport(
            id: 'bug_${DateTime.now().millisecondsSinceEpoch}_${findings.length}',
            title: 'Application Not Responding (ANR) on ${before?.title ?? after.title}',
            description: 'System ANR dialog detected after ${lastAction?.description ?? 'action'}.',
            severity: 'Critical',
            screenName: before?.title ?? after.title,
            reproductionSteps: List<String>.from(recentSteps),
            expectedResult: 'UI thread responds within Android ANR timeout.',
            actualResult: 'System "isn\'t responding" dialog displayed.',
            confidence: 0.96,
            verificationStatus: VerificationStatus.confirmedFailure.label,
          ),
        );
      }
    }

    // 3. Blank screen oracle (non-secure screen with 0 visible elements).
    if (after.traits.isBlank && !after.secure && after.packageName == targetPackage) {
      final fingerprint = 'blank:${after.activityName}';
      if (reportedFingerprints.add(fingerprint)) {
        findings.add(
          BugReport(
            id: 'bug_${DateTime.now().millisecondsSinceEpoch}_${findings.length}',
            title: 'Blank screen rendered (${after.title})',
            description: 'Screen rendered zero visible UI elements and is not flagged FLAG_SECURE.',
            severity: 'High',
            screenName: after.title,
            reproductionSteps: List<String>.from(recentSteps),
            expectedResult: 'Screen displays interactive or informational UI content.',
            actualResult: 'No visible UI nodes detected.',
            confidence: 0.82,
            verificationStatus: VerificationStatus.suspectedIssue.label,
          ),
        );
      }
    }

    // 4. Visible error text oracle.
    for (final el in after.elements) {
      final lower = el.label.toLowerCase();
      if (lower.isEmpty) continue;
      final matched = _errorKeywords.where(lower.contains).toList();
      if (matched.isNotEmpty) {
        final fingerprint = 'err:${after.signature}:${el.label}';
        if (reportedFingerprints.add(fingerprint)) {
          findings.add(
            BugReport(
              id: 'bug_${DateTime.now().millisecondsSinceEpoch}_${findings.length}',
              title: 'Unexpected error displayed on ${after.title}',
              description: 'Detected error message "${el.label}" on ${after.title}.',
              severity: 'High',
              screenName: after.title,
              reproductionSteps: List<String>.from(recentSteps),
              expectedResult: 'Operation completes cleanly without unhandled error text.',
              actualResult: 'UI displayed "${el.label}".',
              confidence: 0.78,
              verificationStatus: VerificationStatus.suspectedIssue.label,
            ),
          );
        }
        break;
      }
    }

    // 5. Dead button oracle (tap succeeded on Android, but screen did not change).
    if (before != null &&
        lastAction != null &&
        lastAction.actionType == ExplorerActionType.tap &&
        lastResult != null &&
        lastResult.ok &&
        before.signature == after.signature &&
        !before.traits.hasDialog &&
        lastAction.element != null &&
        lastAction.element!.label.isNotEmpty) {
      final fingerprint = 'dead:${before.signature}:${lastAction.element!.key}';
      if (reportedFingerprints.add(fingerprint)) {
        findings.add(
          BugReport(
            id: 'bug_${DateTime.now().millisecondsSinceEpoch}_${findings.length}',
            title: 'Unresponsive control "${lastAction.element!.label}"',
            description:
                'Tapping "${lastAction.element!.label}" on ${before.title} produced no observable UI change.',
            severity: 'Medium',
            screenName: before.title,
            reproductionSteps: List<String>.from(recentSteps),
            expectedResult: 'Control navigates or updates screen state.',
            actualResult: 'Screen signature remained unchanged after tap.',
            confidence: 0.72,
            verificationStatus: VerificationStatus.suspectedIssue.label,
          ),
        );
      }
    }

    return findings;
  }
}
