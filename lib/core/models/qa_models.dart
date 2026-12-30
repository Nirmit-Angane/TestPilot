/// Testing depth presets controlling exploration budget.
enum TestDepth {
  quick(50, 'Quick'),
  standard(150, 'Standard'),
  deep(400, 'Deep');

  const TestDepth(this.maxSteps, this.label);
  final int maxSteps;
  final String label;
}

/// Supported QA testing categories for a TestPilot session.
enum TestCategory {
  functional('Functional testing'),
  ui('UI testing'),
  navigation('Navigation testing'),
  inputValidation('Input validation'),
  errorDetection('Error detection'),
  accessibility('Accessibility checks');

  const TestCategory(this.label);
  final String label;
}

/// Execution outcome for an individual test case.
enum TestCaseStatus { passed, failed, notExecuted, skipped }

/// Verification accuracy classification required for reporting.
enum VerificationStatus {
  confirmedFailure('Confirmed failure'),
  suspectedIssue('Suspected issue'),
  aiObservation('AI observation requiring manual verification'),
  notExecuted('Test not executed'),
  skipped('Test skipped');

  const VerificationStatus(this.label);
  final String label;
}

/// Metadata extracted from a selected `.apk` file and native Android package check.
class ApkMetadata {
  const ApkMetadata({
    required this.filePath,
    required this.fileSizeBytes,
    required this.appName,
    required this.packageName,
    required this.versionName,
    required this.versionCode,
    required this.minSdk,
    required this.isInstalled,
    this.iconBase64,
    this.metadataResolvedNatively = false,
  });

  factory ApkMetadata.fromMap(Map<String, Object?> map) {
    return ApkMetadata(
      filePath: map['filePath']?.toString() ?? '',
      fileSizeBytes: (map['fileSizeBytes'] as num?)?.toInt() ?? 0,
      appName: map['appName']?.toString() ?? 'Unknown app',
      packageName: map['packageName']?.toString() ?? '',
      versionName: map['versionName']?.toString() ?? '0.0.0',
      versionCode: (map['versionCode'] as num?)?.toInt() ?? 0,
      minSdk: (map['minSdk'] as num?)?.toInt() ?? 0,
      isInstalled: map['isInstalled'] == true,
      iconBase64: map['iconBase64']?.toString(),
      metadataResolvedNatively: map['metadataResolvedNatively'] == true,
    );
  }

  final String filePath;
  final int fileSizeBytes;
  final String appName;
  final String packageName;
  final String versionName;
  final int versionCode;
  final int minSdk;
  final bool isInstalled;
  final String? iconBase64;
  final bool metadataResolvedNatively;

  String get formattedSize {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'filePath': filePath,
        'fileSizeBytes': fileSizeBytes,
        'appName': appName,
        'packageName': packageName,
        'versionName': versionName,
        'versionCode': versionCode,
        'minSdk': minSdk,
        'isInstalled': isInstalled,
        'iconBase64': iconBase64,
        'metadataResolvedNatively': metadataResolvedNatively,
      };
}

/// Planned step inside a [TestScenario].
class PlannedStep {
  const PlannedStep({
    required this.action,
    required this.expected,
    this.targetHint,
  });

  factory PlannedStep.fromJson(Map<String, dynamic> json) {
    return PlannedStep(
      action: json['action']?.toString().trim() ?? '',
      expected: json['expected']?.toString().trim() ?? '',
      targetHint: json['targetHint']?.toString(),
    );
  }

  final String action;
  final String expected;
  final String? targetHint;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'action': action,
        'expected': expected,
        if (targetHint != null) 'targetHint': targetHint,
      };
}

/// Individual test case derived from a scenario.
class TestCase {
  const TestCase({
    required this.id,
    required this.scenarioId,
    required this.title,
    required this.expectedResult,
    this.actualResult = '',
    this.status = TestCaseStatus.notExecuted,
  });

  factory TestCase.fromJson(Map<String, dynamic> json) {
    return TestCase(
      id: json['id']?.toString() ?? '',
      scenarioId: json['scenarioId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      expectedResult: json['expectedResult']?.toString() ?? '',
      actualResult: json['actualResult']?.toString() ?? '',
      status: TestCaseStatus.values.firstWhere(
        (TestCaseStatus s) => s.name == json['status'],
        orElse: () => TestCaseStatus.notExecuted,
      ),
    );
  }

  final String id;
  final String scenarioId;
  final String title;
  final String expectedResult;
  final String actualResult;
  final TestCaseStatus status;

  TestCase copyWith({
    String? actualResult,
    TestCaseStatus? status,
  }) {
    return TestCase(
      id: id,
      scenarioId: scenarioId,
      title: title,
      expectedResult: expectedResult,
      actualResult: actualResult ?? this.actualResult,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'scenarioId': scenarioId,
        'title': title,
        'expectedResult': expectedResult,
        'actualResult': actualResult,
        'status': status.name,
      };
}

/// Structured test scenario generated by AI or the rule-based fallback planner.
class TestScenario {
  const TestScenario({
    required this.id,
    required this.name,
    required this.priority,
    required this.steps,
    this.source = 'rule_based',
    this.testCases = const <TestCase>[],
  });

  factory TestScenario.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'] as List<dynamic>? ?? const <dynamic>[];
    final rawCases = json['testCases'] as List<dynamic>? ?? const <dynamic>[];
    return TestScenario(
      id: json['id']?.toString() ??
          'sc_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name']?.toString().trim() ?? '',
      priority: json['priority']?.toString().toLowerCase() ?? 'medium',
      source: json['source']?.toString() ?? 'ai',
      steps: rawSteps
          .whereType<Map<String, dynamic>>()
          .map(PlannedStep.fromJson)
          .toList(),
      testCases: rawCases
          .whereType<Map<String, dynamic>>()
          .map(TestCase.fromJson)
          .toList(),
    );
  }

  final String id;
  final String name;
  final String priority; // high | medium | low
  final String source; // ai | rule_based
  final List<PlannedStep> steps;
  final List<TestCase> testCases;

  TestScenario copyWith({
    String? name,
    String? priority,
    String? source,
    List<PlannedStep>? steps,
    List<TestCase>? testCases,
  }) {
    return TestScenario(
      id: id,
      name: name ?? this.name,
      priority: priority ?? this.priority,
      source: source ?? this.source,
      steps: steps ?? this.steps,
      testCases: testCases ?? this.testCases,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'priority': priority,
        'source': source,
        'steps': steps.map((PlannedStep s) => s.toJson()).toList(),
        'testCases': testCases.map((TestCase c) => c.toJson()).toList(),
      };
}

/// Executed step captured from the backend event stream.
class TestStep {
  const TestStep({
    required this.id,
    required this.sessionId,
    required this.stepNumber,
    required this.action,
    required this.screenName,
    required this.status,
    required this.timestampSeconds,
    this.detail = '',
    this.screenshotPath,
  });

  final String id;
  final String sessionId;
  final int stepNumber;
  final String action;
  final String screenName;
  final String status; // started | passed | failed | warning
  final int timestampSeconds;
  final String detail;
  final String? screenshotPath;

  String get formattedTimestamp {
    final mins = (timestampSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (timestampSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }
}

/// Structured bug finding matching the Section 10 specification.
class BugReport {
  const BugReport({
    required this.id,
    required this.title,
    required this.description,
    required this.severity,
    required this.screenName,
    required this.reproductionSteps,
    required this.expectedResult,
    required this.actualResult,
    required this.confidence,
    required this.verificationStatus,
    this.screenshotPath,
    this.videoTimestamp,
  });

  factory BugReport.fromJson(Map<String, dynamic> json) {
    final rawSteps =
        json['reproductionSteps'] as List<dynamic>? ?? const <dynamic>[];
    return BugReport(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'medium',
      screenName: json['screenName']?.toString() ?? 'Unknown',
      reproductionSteps: rawSteps.map((dynamic e) => e.toString()).toList(),
      expectedResult: json['expectedResult']?.toString() ?? '',
      actualResult: json['actualResult']?.toString() ?? '',
      screenshotPath: json['screenshotPath']?.toString(),
      videoTimestamp: (json['videoTimestamp'] as num?)?.toDouble(),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      verificationStatus: json['verificationStatus']?.toString() ??
          VerificationStatus.confirmedFailure.label,
    );
  }

  final String id;
  final String title;
  final String description;
  final String severity;
  final String screenName;
  final List<String> reproductionSteps;
  final String expectedResult;
  final String actualResult;
  final String? screenshotPath;
  final double? videoTimestamp;
  final double confidence;
  final String verificationStatus;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'description': description,
        'severity': severity,
        'screenName': screenName,
        'reproductionSteps': reproductionSteps,
        'expectedResult': expectedResult,
        'actualResult': actualResult,
        'screenshotPath': screenshotPath,
        'videoTimestamp': videoTimestamp,
        'confidence': confidence,
        'verificationStatus': verificationStatus,
      };
}

/// Captured evidence artifact (screenshot or video clip).
class TestEvidence {
  const TestEvidence({
    required this.id,
    required this.sessionId,
    required this.kind,
    required this.filePath,
    required this.timestampSeconds,
    this.bugId,
    this.caption = '',
  });

  final String id;
  final String sessionId;
  final String? bugId;
  final String kind; // screenshot | video | log
  final String filePath;
  final int timestampSeconds;
  final String caption;
}

/// Aggregated execution statistics computed strictly from session data.
class TestSummary {
  const TestSummary({
    required this.totalScenarios,
    required this.totalCases,
    required this.passedCases,
    required this.failedCases,
    required this.skippedCases,
    required this.notExecutedCases,
    required this.totalSteps,
    required this.confirmedBugs,
    required this.suspectedBugs,
    required this.a11yIssues,
    required this.durationSeconds,
    required this.screensVisited,
  });

  final int totalScenarios;
  final int totalCases;
  final int passedCases;
  final int failedCases;
  final int skippedCases;
  final int notExecutedCases;
  final int totalSteps;
  final int confirmedBugs;
  final int suspectedBugs;
  final int a11yIssues;
  final int durationSeconds;
  final int screensVisited;
}

/// Complete QA testing session record backing Live Monitoring, SQLite, and Reports.
class TestSession {
  const TestSession({
    required this.id,
    required this.app,
    required this.objective,
    required this.depth,
    required this.categories,
    required this.environment,
    required this.status,
    required this.startedAt,
    required this.scenarios,
    required this.steps,
    required this.bugs,
    required this.evidence,
    this.additionalInstructions = '',
    this.endedAt,
    this.a11yIssues = const <String>[],
    this.aiObservations = const <String>[],
    this.recommendations = const <String>[],
    this.isDemoMode = false,
  });

  final String id;
  final ApkMetadata app;
  final String objective;
  final TestDepth depth;
  final List<TestCategory> categories;
  final String additionalInstructions;
  final String environment;
  final String status; // planned | running | paused | completed | stopped | failed
  final DateTime startedAt;
  final DateTime? endedAt;
  final List<TestScenario> scenarios;
  final List<TestStep> steps;
  final List<BugReport> bugs;
  final List<TestEvidence> evidence;
  final List<String> a11yIssues;
  final List<String> aiObservations;
  final List<String> recommendations;
  final bool isDemoMode;

  TestSummary get summary {
    final allCases = scenarios.expand((TestScenario s) => s.testCases).toList();
    final passed = allCases
        .where((TestCase c) => c.status == TestCaseStatus.passed)
        .length;
    final failed = allCases
        .where((TestCase c) => c.status == TestCaseStatus.failed)
        .length;
    final skipped = allCases
        .where((TestCase c) => c.status == TestCaseStatus.skipped)
        .length;
    final notExecuted = allCases
        .where((TestCase c) => c.status == TestCaseStatus.notExecuted)
        .length;
    final confirmed = bugs
        .where(
          (BugReport b) =>
              b.verificationStatus == VerificationStatus.confirmedFailure.label,
        )
        .length;
    final suspected = bugs.length - confirmed;
    final screens = steps
        .map((TestStep s) => s.screenName)
        // TestPilot's own log lines are not screens of the tested app.
        .where((String s) => s.isNotEmpty && s != '—' && s != 'TestPilot')
        .toSet()
        .length;
    final duration = endedAt != null
        ? endedAt!.difference(startedAt).inSeconds
        : (steps.isNotEmpty ? steps.last.timestampSeconds : 0);

    return TestSummary(
      totalScenarios: scenarios.length,
      totalCases: allCases.length,
      passedCases: passed,
      failedCases: failed,
      skippedCases: skipped,
      notExecutedCases: notExecuted,
      totalSteps: steps.length,
      confirmedBugs: confirmed,
      suspectedBugs: suspected,
      a11yIssues: a11yIssues.length,
      durationSeconds: duration < 0 ? 0 : duration,
      screensVisited: screens,
    );
  }
}

/// Typed event emitted by Android Kotlin over `EventChannel("testpilot/events")`.
class NativeEvent {
  const NativeEvent({
    required this.type,
    required this.timestampMs,
    this.sessionId = '',
    this.screenName = '',
    this.packageName = '',
    this.action = '',
    this.message = '',
    this.screenshotPath,
    this.payload = const <String, Object?>{},
  });

  factory NativeEvent.fromDynamic(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return NativeEvent(
        type: 'unknown',
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        message: raw?.toString() ?? '',
      );
    }
    final map = <String, Object?>{};
    raw.forEach((Object? key, Object? value) {
      if (key != null) map[key.toString()] = value;
    });

    return NativeEvent(
      type: map['type']?.toString() ?? 'unknown',
      timestampMs: (map['timestampMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      sessionId: map['sessionId']?.toString() ?? '',
      screenName: map['screenName']?.toString() ?? '',
      packageName: map['packageName']?.toString() ?? '',
      action: map['action']?.toString() ?? '',
      message: map['message']?.toString() ?? '',
      screenshotPath: map['screenshotPath']?.toString(),
      payload: map,
    );
  }

  final String type;
  final int timestampMs;
  final String sessionId;
  final String screenName;
  final String packageName;
  final String action;
  final String message;
  final String? screenshotPath;
  final Map<String, Object?> payload;
}

/// Structured outcome of a native accessibility action (`action_result_v1`).
class ActionResult {
  const ActionResult({
    required this.ok,
    required this.durationMs,
    this.error,
    this.usedFallbackGesture = false,
  });

  factory ActionResult.fromMap(Map<Object?, Object?> raw) {
    return ActionResult(
      ok: raw['ok'] == true,
      durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
      error: raw['error']?.toString(),
      usedFallbackGesture: raw['usedFallbackGesture'] == true,
    );
  }

  final bool ok;
  final String? error;
  final int durationMs;
  final bool usedFallbackGesture;

  Map<String, Object?> toMap() => <String, Object?>{
        'schemaVersion': 1,
        'ok': ok,
        'error': error,
        'durationMs': durationMs,
        'usedFallbackGesture': usedFallbackGesture,
      };
}
