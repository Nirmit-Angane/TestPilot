import '../../../core/models/qa_models.dart';
import '../perception/screen_model.dart';
import '../explorer/explorer.dart';

final RegExp _refusal = RegExp(
  r'invalid|incorrect|wrong|required|must |try again',
  caseSensitive: false,
);

/// Automated bug detectors run after each step in [SessionLoop].
class OracleRunner {
  static final RegExp _errorWords = RegExp(
    r'\b(null|undefined|exception|stack ?trace|fatal error)\b'
    r'|something went wrong|unexpected error|internal server error'
    r'|\b(error|http|status)[ :]*(404|500|502|503)\b',
    caseSensitive: false,
  );
  static final RegExp _nanWord = RegExp(r'\bNaN\b');

  static final RegExp _mediumSeverityWords = RegExp(
    r'\b(null|undefined)\b',
    caseSensitive: false,
  );

  bool _looksLikeError(String label) =>
      _errorWords.hasMatch(label) || _nanWord.hasMatch(label);

  String _errorSeverity(String label) =>
      (_mediumSeverityWords.hasMatch(label) || _nanWord.hasMatch(label))
          ? 'Medium'
          : 'High';

  List<BugReport> evaluate({
    required ScreenSnapshot? before,
    required ScreenSnapshot after,
    required ProposedAction? lastAction,
    required ActionResult? lastResult,
    required String targetPackage,
    required List<String> recentSteps,
    required Set<String> reportedFingerprints,
    Set<String> typedInputs = const <String>{},
    double? videoTimestampSeconds,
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
            videoTimestamp: videoTimestampSeconds,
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
            videoTimestamp: videoTimestampSeconds,
            confidence: 0.96,
            verificationStatus: VerificationStatus.confirmedFailure.label,
          ),
        );
      }
    }

    // 3. Blank screen oracle (non-secure screen with 0 visible elements).
    // Not after Back or app start (no last action): those are blank while
    // Android redraws. SessionLoop has already waited and looked again.
    if (lastAction != null &&
        lastAction.actionType != ExplorerActionType.global &&
        targetPackage.isNotEmpty &&
        after.packageName == targetPackage &&
        after.traits.isBlank &&
        !after.secure &&
        // Android's own dialogs (app not responding) are not the app's screen.
        !after.activityName.startsWith('com.android.server.')) {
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
            videoTimestamp: videoTimestampSeconds,
            confidence: 0.82,
            verificationStatus: VerificationStatus.suspectedIssue.label,
          ),
        );
      }
    }

    // 4. Visible error text oracle (exclude editable fields, user-typed inputs, and screen title).
    final titleLower = after.title.trim().toLowerCase();
    for (final el in after.elements) {
      if (el.editable) continue;
      final label = el.label.trim();
      if (label.isEmpty) continue;
      final lower = label.toLowerCase();
      if (lower == titleLower) continue;
      if (typedInputs.any((String typed) => typed.toLowerCase() == lower)) {
        continue;
      }
      if (_looksLikeError(label)) {
        final fingerprint = 'err:${after.signature}';
        if (reportedFingerprints.add(fingerprint)) {
          findings.add(
            BugReport(
              id: 'bug_${DateTime.now().millisecondsSinceEpoch}_${findings.length}',
              title: 'Unexpected error displayed on ${after.title}',
              description: 'Detected error message "$label" on ${after.title}.',
              severity: _errorSeverity(label),
              screenName: after.title,
              reproductionSteps: List<String>.from(recentSteps),
              expectedResult: 'Operation completes cleanly without unhandled error text.',
              actualResult: 'UI displayed "$label".',
              videoTimestamp: videoTimestampSeconds,
              confidence: 0.80,
              verificationStatus: VerificationStatus.suspectedIssue.label,
            ),
          );
        }
        break;
      }
    }

    // 5. Dead button oracle (tap succeeded on Android, but screen/IME/node count unchanged).
    if (before != null &&
        (targetPackage.isEmpty || before.packageName == targetPackage) &&
        lastAction != null &&
        lastAction.actionType == ExplorerActionType.tap &&
        !lastAction.isRetry &&
        lastResult != null &&
        lastResult.ok &&
        before.signature == after.signature &&
        before.imeVisible == after.imeVisible &&
        before.elements.length == after.elements.length &&
        !before.traits.hasDialog &&
        // The same error shown again means the button did answer.
        !after.elements.any(
          (e) => !e.editable && _refusal.hasMatch(e.label),
        ) &&
        lastAction.element != null &&
        lastAction.element!.label.isNotEmpty) {
      final fingerprint =
          'dead:${before.title}:${lastAction.element!.label.toLowerCase()}';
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
            videoTimestamp: videoTimestampSeconds,
            confidence: 0.72,
            verificationStatus: VerificationStatus.suspectedIssue.label,
          ),
        );
      }
    }

    return findings;
  }
}

/// Checks live UI nodes for accessibility defects (missing labels and small tap targets).
class A11yOracle {
  static List<String> audit(
    ScreenSnapshot screen, {
    required String targetPackage,
    required Set<String> reportedA11yKeys,
  }) {
    if (targetPackage.isNotEmpty && screen.packageName != targetPackage) {
      return const <String>[];
    }

    final issues = <String>[];
    // Approximate px-to-dp scale (baseline 360dp width).
    final scale = screen.screenWidth > 0 ? (screen.screenWidth / 360.0) : 3.0;
    final minTargetPx = 44.0 * scale;

    for (final el in screen.elements) {
      if (!el.isInteractive || el.scrollable) continue;

      if (el.label.isEmpty && (el.resId == null || el.resId!.isEmpty)) {
        final key = 'a11y:unlabeled:${screen.title}:${el.key}';
        if (reportedA11yKeys.add(key)) {
          issues.add(
            '[${screen.title}] Interactive ${el.className.split('.').last} missing accessible label at (${el.bounds.centerX.round()}, ${el.bounds.centerY.round()})',
          );
        }
      }

      if (el.bounds.width < minTargetPx || el.bounds.height < minTargetPx) {
        final label = el.label.isNotEmpty ? el.label : el.className.split('.').last;
        final key = 'a11y:small:${screen.title}:$label';
        if (reportedA11yKeys.add(key)) {
          issues.add(
            '[${screen.title}] Small touch target (${el.bounds.width}x${el.bounds.height}px < ${minTargetPx.round()}px): "$label"',
          );
        }
      }
    }

    return issues;
  }
}
