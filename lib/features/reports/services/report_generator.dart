import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/models/qa_models.dart';
import '../../../core/utils/plain_text.dart';

/// Generates structured Markdown (`testpilot-report.md`) and multi-page PDF QA
/// reports strictly from recorded [TestSession] data and evidence.
class ReportGenerator {
  const ReportGenerator();

  static const String markdownFileName = 'testpilot-report.md';

  /// Reports are shared, so they never carry a private path.
  static String _fileName(String path) => path.split(RegExp(r'[/\\]')).last;

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// `31 Dec 2026, 14:05`
  static String _date(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}, '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  /// The app counts every one of these as a bug, so the total comes first.
  static String _bugCount(TestSummary s) =>
      '${s.confirmedBugs + s.suspectedBugs} '
      '(${s.confirmedBugs} confirmed, ${s.suspectedBugs} not yet confirmed)';

  /// Generates a complete 19-section Markdown QA report for [session].
  static String generateMarkdown(TestSession session) {
    final summary = session.summary;
    final allCases = session.scenarios
        .expand((TestScenario s) => s.testCases)
        .toList();
    final passedCases = allCases
        .where((TestCase c) => c.status == TestCaseStatus.passed)
        .toList();
    final failedCases = allCases
        .where((TestCase c) => c.status == TestCaseStatus.failed)
        .toList();
    final unexecutedCases = allCases
        .where(
          (TestCase c) =>
              c.status == TestCaseStatus.notExecuted ||
              c.status == TestCaseStatus.skipped,
        )
        .toList();

    final buf = StringBuffer()
      ..writeln('# TestPilot QA Test Report')
      ..writeln()
      ..writeln(
        session.isDemoMode
            ? '**Notice:** Executed in Demo Mode (simulated events for UI verification).'
            : '**Generated from recorded native TestPilot session evidence.**',
      )
      ..writeln()
      ..writeln('## 1. Session Information')
      ..writeln('- **Status:** ${session.status}')
      ..writeln('- **Started At:** ${_date(session.startedAt)}')
      ..writeln(
        '- **Ended At:** ${session.endedAt == null ? 'In progress' : _date(session.endedAt!)}',
      )
      ..writeln('- **Testing Depth:** ${session.depth.label} (${session.depth.maxSteps} max steps)')
      ..writeln()
      ..writeln('## 2. Target Application Information')
      ..writeln('- **App Name:** ${session.app.appName}')
      ..writeln('- **Package Name:** `${session.app.packageName}`')
      ..writeln('- **Version:** ${session.app.versionName}')
      ..writeln('- **Min SDK:** ${session.app.minSdk > 0 ? 'API ${session.app.minSdk}' : 'Not resolved'}')
      // Installed apps come without a file, so there is no size to show.
      ..write(
        session.app.fileSizeBytes > 0
            ? '- **APK Size:** ${session.app.formattedSize}\n'
            : '',
      )
      ..writeln()
      ..writeln('## 3. Testing Objective')
      ..writeln(session.objective.isEmpty ? '_No objective provided._' : session.objective)
      ..writeln()
      ..writeln('## 4. Testing Environment')
      ..writeln('- **Environment:** ${session.environment}')
      ..writeln(
        '- **Categories:** ${session.categories.map((TestCategory c) => c.label).join(', ')}',
      )
      ..writeln()
      ..writeln('## 5. Test Execution Summary')
      ..writeln('| Metric | Value |')
      ..writeln('|---|---|')
      ..writeln('| Scenarios | ${summary.totalScenarios} |')
      ..writeln('| Total Test Cases | ${summary.totalCases} |')
      ..writeln('| Passed Test Cases | ${summary.passedCases} |')
      ..writeln('| Failed Test Cases | ${summary.failedCases} |')
      ..writeln('| Skipped / Not Executed | ${summary.skippedCases + summary.notExecutedCases} |')
      ..writeln('| Executed Steps | ${summary.totalSteps} |')
      ..writeln('| Bugs | ${_bugCount(summary)} |')
      ..writeln('| Accessibility Findings | ${summary.a11yIssues} |')
      ..writeln('| Screens Visited | ${summary.screensVisited} |')
      ..writeln('| Duration (s) | ${summary.durationSeconds} |')
      ..writeln()
      ..writeln('## 6. Passed Test Cases');

    if (passedCases.isEmpty) {
      buf.writeln('_No passed test cases recorded._');
    } else {
      for (final tc in passedCases) {
        buf.writeln('- **[Passed]** ${tc.title} — Expected: ${tc.expectedResult}');
      }
    }

    buf
      ..writeln()
      ..writeln('## 7. Failed Test Cases');
    if (failedCases.isEmpty) {
      buf.writeln('_No failed test cases recorded._');
    } else {
      for (final tc in failedCases) {
        buf.writeln(
          '- **[Confirmed failure]** ${tc.title} — Actual: ${tc.actualResult.isEmpty ? 'Failure recorded' : tc.actualResult}',
        );
      }
    }

    if (unexecutedCases.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('### Not Executed / Skipped Test Cases');
      for (final tc in unexecutedCases) {
        final label = tc.status == TestCaseStatus.skipped
            ? VerificationStatus.skipped.label
            : VerificationStatus.notExecuted.label;
        buf.writeln('- **[$label]** ${tc.title}');
      }
    }

    buf
      ..writeln()
      ..writeln('## 8. Detected Bugs & Severity Classification');
    if (session.bugs.isEmpty) {
      buf.writeln('_No bugs detected during this session._');
    } else {
      for (final bug in session.bugs) {
        buf
          ..writeln('### ${plainNames(bug.title)}')
          ..writeln('- **Severity:** ${bug.severity}')
          ..writeln('- **Verification Status:** ${bug.verificationStatus}')
          ..writeln('- **Confidence:** ${(bug.confidence * 100).round()}%')
          ..writeln('- **Screen:** ${plainNames(bug.screenName)}')
          ..writeln('- **Description:** ${plainNames(bug.description)}')
          ..writeln('- **Expected Result:** ${bug.expectedResult}')
          ..writeln('- **Actual Result:** ${plainNames(bug.actualResult)}')
          ..writeln(
            '- **Screenshot:** ${bug.screenshotPath == null ? 'Unavailable' : _fileName(bug.screenshotPath!)}',
          )
          ..writeln(
            '- **Video Timestamp:** ${bug.videoTimestamp != null ? '${bug.videoTimestamp!.toStringAsFixed(1)} s' : 'Unavailable'}',
          )
          ..writeln('- **Steps to Reproduce:**');
        if (bug.reproductionSteps.isEmpty) {
          buf.writeln('  1. _No steps captured._');
        } else {
          for (var i = 0; i < bug.reproductionSteps.length; i++) {
            buf.writeln('  ${i + 1}. ${plainNames(bug.reproductionSteps[i])}');
          }
        }
        buf.writeln();
      }
    }

    buf
      ..writeln('## 9. Evidence & Screenshots')
      ..writeln(
        session.evidence.isEmpty
            ? '_No external screenshot or video files captured._'
            : session.evidence
                .map(
                  (TestEvidence ev) =>
                      '- `[${ev.kind}]` `${_fileName(ev.filePath)}` (${ev.timestampSeconds}s) — ${ev.caption}',
                )
                .join('\n'),
      )
      ..writeln()
      ..writeln('## 10. Accessibility Findings')
      ..writeln(
        session.a11yIssues.isEmpty
            ? '_No accessibility issues recorded._'
            : session.a11yIssues.map((String s) => '- ${plainNames(s)}').join('\n'),
      )
      ..writeln()
      ..writeln('## 11. AI Observations (Requiring Manual Verification)')
      ..writeln(
        session.aiObservations.isEmpty
            ? '_None recorded._'
            : session.aiObservations.map((String s) => '- $s').join('\n'),
      )
      ..writeln()
      ..writeln('## 12. Recommendations')
      ..writeln(
        session.recommendations.isEmpty
            ? '- Review confirmed failures and reproduction steps above before release.'
            : session.recommendations.map((String s) => '- $s').join('\n'),
      )
      ..writeln()
      ..writeln('## 13. Final Summary')
      ..writeln(
        'The test ended with **bugs: ${_bugCount(summary)}** '
        'and **${summary.totalSteps} executed step(s)** '
        'across **${summary.screensVisited} screen(s)**.',
      );

    return buf.toString();
  }

  /// Writes `testpilot-report.md` into the application documents directory.
  static Future<File> saveMarkdownFile(TestSession session) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final file = File('${docsDir.path}/$markdownFileName');
    final markdown = generateMarkdown(session);
    return file.writeAsString(markdown);
  }

  /// Generates a multi-page branded PDF QA report for [session].
  static Future<Uint8List> generatePdf(TestSession session) async {
    final doc = pw.Document();
    final summary = session.summary;

    final bugImages = <String, pw.MemoryImage>{};
    for (final bug in session.bugs) {
      final path = bug.screenshotPath;
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty) {
            bugImages[bug.id] = pw.MemoryImage(bytes);
          }
        }
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (pw.Context ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text(
                'TestPilot QA Report',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                session.app.appName,
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
        ),
        footer: (pw.Context ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: <pw.Widget>[
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
        ),
        build: (pw.Context ctx) => <pw.Widget>[
          pw.SizedBox(height: 12),
          pw.Text(
            'Target Application: ${session.app.appName} (${session.app.packageName})',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Version: ${session.app.versionName} • Depth: ${session.depth.label} • Environment: ${session.environment}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Objective: ${session.objective}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Execution Summary',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const <String>['Metric', 'Count'],
            data: <List<String>>[
              <String>['Scenarios', '${summary.totalScenarios}'],
              <String>['Passed Cases', '${summary.passedCases}'],
              <String>['Failed Cases', '${summary.failedCases}'],
              <String>[
                'Not Executed / Skipped',
                '${summary.notExecutedCases + summary.skippedCases}',
              ],
              <String>['Executed Steps', '${summary.totalSteps}'],
              <String>['Bugs', _bugCount(summary)],
              <String>['Screens Visited', '${summary.screensVisited}'],
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Detected Bugs',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (session.bugs.isEmpty)
            pw.Text('No bugs detected.', style: const pw.TextStyle(fontSize: 10))
          else
            ...session.bugs.map((BugReport bug) {
              final img = bugImages[bug.id];
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: <pw.Widget>[
                        pw.Text(
                          plainNames(bug.title),
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          '${bug.severity} • ${bug.verificationStatus}',
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.red700,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Screen: ${plainNames(bug.screenName)}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Expected: ${bug.expectedResult}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      'Actual: ${plainNames(bug.actualResult)}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    if (bug.reproductionSteps.isNotEmpty) ...<pw.Widget>[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Steps to reproduce:',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      ...bug.reproductionSteps.asMap().entries.map(
                            (e) => pw.Text(
                              '${e.key + 1}. ${plainNames(e.value)}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ),
                    ],
                    if (img != null) ...<pw.Widget>[
                      pw.SizedBox(height: 6),
                      pw.Image(img, height: 140),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );

    return doc.save();
  }
}
