import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/features/reports/services/report_generator.dart';

void main() {
  TestSession buildSampleSession() {
    const app = ApkMetadata(
      filePath: '/storage/emulated/0/Download/buggyshop.apk',
      fileSizeBytes: 5242880,
      appName: 'BuggyShop',
      packageName: 'com.example.buggyshop',
      versionName: '1.0.3',
      versionCode: 3,
      minSdk: 30,
      isInstalled: true,
    );

    const scenario = TestScenario(
      id: 'sc_1',
      name: 'Sign up validation',
      priority: 'high',
      source: 'rule_based',
      steps: <PlannedStep>[
        PlannedStep(
          action: 'Enter 70-char name',
          expected: 'Validation error shown',
        ),
      ],
      testCases: <TestCase>[
        TestCase(
          id: 'tc_1',
          scenarioId: 'sc_1',
          title: 'Enter 70-char name',
          expectedResult: 'Validation error shown',
          actualResult: 'App crashed',
          status: TestCaseStatus.failed,
        ),
        TestCase(
          id: 'tc_2',
          scenarioId: 'sc_1',
          title: 'Open Home screen',
          expectedResult: 'Home loads',
          status: TestCaseStatus.passed,
        ),
      ],
    );

    const bug = BugReport(
      id: 'bug_1',
      title: 'Crash on 70-char name',
      description: 'SQLiteConstraintException on submit',
      severity: 'Critical',
      screenName: 'Create account',
      reproductionSteps: <String>['Open app', 'Tap Create account', 'Submit'],
      expectedResult: 'Validation message shown',
      actualResult: 'BuggyShop keeps stopping',
      videoTimestamp: 19.0,
      confidence: 0.95,
      verificationStatus: 'Confirmed failure',
    );

    return TestSession(
      id: 'sess_123',
      app: app,
      objective: 'Test signup and form validation',
      depth: TestDepth.quick,
      categories: const <TestCategory>[
        TestCategory.functional,
        TestCategory.inputValidation,
      ],
      environment: 'Android 16 (API 36)',
      status: 'completed',
      startedAt: DateTime(2026, 12, 19, 10, 0, 0),
      endedAt: DateTime(2026, 12, 19, 10, 2, 0),
      scenarios: const <TestScenario>[scenario],
      steps: const <TestStep>[
        TestStep(
          id: 's1',
          sessionId: 'sess_123',
          stepNumber: 1,
          action: 'Application launched',
          screenName: 'Create account',
          status: 'passed',
          timestampSeconds: 4,
        ),
      ],
      bugs: const <BugReport>[bug],
      evidence: const <TestEvidence>[],
    );
  }

  group('ReportGenerator', () {
    test('generateMarkdown includes all sections and accurate stats', () {
      final session = buildSampleSession();
      final md = ReportGenerator.generateMarkdown(session);

      expect(md, contains('# TestPilot QA Test Report'));
      // UI-106: the internal id means nothing to the reader.
      expect(md, isNot(contains('sess_123')));
      expect(md, contains('BuggyShop'));
      expect(md, contains('Crash on 70-char name'));
      expect(md, contains('Confirmed failure'));
      expect(md, contains('19.0 s'));
      // UI-112: a date a person can read.
      expect(md, matches(RegExp(r'Started At:\*\* \d{1,2} [A-Z][a-z]{2} \d{4}, \d\d:\d\d\n')));
    });

    test('generatePdf produces non-empty valid PDF bytes', () async {
      final session = buildSampleSession();
      final bytes = await ReportGenerator.generatePdf(session);

      expect(bytes, isNotEmpty);
      // PDF magic header "%PDF-"
      expect(String.fromCharCodes(bytes.take(5)), equals('%PDF-'));
    });

    test('UI-112: empty sections are left out', () {
      final md = ReportGenerator.generateMarkdown(buildSampleSession());
      expect(md, isNot(contains('## Evidence')));
      expect(md, isNot(contains('## Accessibility Findings')));
      expect(md, isNot(contains('## Recommendations')));
      expect(md, isNot(contains('\n> ')));
    });

    test('TestSession.summary computes exact counts', () {
      final session = buildSampleSession();
      final summary = session.summary;

      expect(summary.totalScenarios, equals(1));
      expect(summary.passedCases, equals(1));
      expect(summary.failedCases, equals(1));
      expect(summary.confirmedBugs, equals(1));
      expect(summary.durationSeconds, equals(120));
    });
  });
}
