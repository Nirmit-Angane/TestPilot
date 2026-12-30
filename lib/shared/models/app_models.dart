import '../../shared/widgets/tp_badges.dart';

/// Installed Android application metadata shown in Choose an app & History.
class TargetApp {
  const TargetApp({
    required this.id,
    required this.name,
    required this.packageName,
    required this.version,
    this.isDebug = true,
    this.isSystem = false,
    this.lastTestedLabel = 'Never',
    this.iconKey = 'shop',
  });

  final String id;
  final String name;
  final String packageName;
  final String version;
  final bool isDebug;
  final bool isSystem;
  final String lastTestedLabel;
  final String iconKey;
}

/// Optional test account credentials stored locally for login exploration.
class TestAccountConfig {
  const TestAccountConfig({
    this.emailOrUsername = '',
    this.password = '',
    this.phoneOrPin = '',
    this.tryWrongLogins = true,
  });

  final String emailOrUsername;
  final String password;
  final String phoneOrPin;
  final bool tryWrongLogins;

  bool get isConfigured => emailOrUsername.trim().isNotEmpty;

  TestAccountConfig copyWith({
    String? emailOrUsername,
    String? password,
    String? phoneOrPin,
    bool? tryWrongLogins,
  }) {
    return TestAccountConfig(
      emailOrUsername: emailOrUsername ?? this.emailOrUsername,
      password: password ?? this.password,
      phoneOrPin: phoneOrPin ?? this.phoneOrPin,
      tryWrongLogins: tryWrongLogins ?? this.tryWrongLogins,
    );
  }
}

/// Developer expectation rule evaluated by TestPilot during a test run.
class AppExpectation {
  const AppExpectation({
    required this.id,
    required this.text,
    this.isEnabled = true,
    this.resultLabel = 'Passed',
  });

  final String id;
  final String text;
  final bool isEnabled;
  final String resultLabel;

  AppExpectation copyWith({
    String? id,
    String? text,
    bool? isEnabled,
    String? resultLabel,
  }) {
    return AppExpectation(
      id: id ?? this.id,
      text: text ?? this.text,
      isEnabled: isEnabled ?? this.isEnabled,
      resultLabel: resultLabel ?? this.resultLabel,
    );
  }
}

enum BugStatus { open, fixed, notABug }

enum StepStatus { passed, crash, warning, running }

/// Individual action step executed during a test run.
class TestStepRecord {
  const TestStepRecord({
    required this.stepNumber,
    required this.timestamp,
    required this.actionLabel,
    required this.screenName,
    required this.detail,
    this.status = StepStatus.passed,
  });

  final int stepNumber;
  final String timestamp;
  final String actionLabel;
  final String screenName;
  final String detail;
  final StepStatus status;
}

/// Verified bug or crash finding with reproduction steps and device telemetry.
class BugFinding {
  const BugFinding({
    required this.id,
    required this.title,
    required this.severity,
    required this.stepNumber,
    required this.screenName,
    required this.errorBanner,
    required this.expected,
    required this.actual,
    required this.aiHypothesis,
    required this.crashLog,
    required this.videoClipName,
    required this.videoDuration,
    required this.deviceName,
    required this.androidVersion,
    required this.appVersion,
    required this.freeMemory,
    required this.temperature,
    required this.battery,
    required this.stepsToReproduce,
    this.status = BugStatus.open,
    this.isReproduced = false,
    this.githubIssueNumber,
  });

  final String id;
  final String title;
  final BugSeverity severity;
  final int stepNumber;
  final String screenName;
  final String errorBanner;
  final String expected;
  final String actual;
  final String aiHypothesis;
  final String crashLog;
  final String videoClipName;
  final String videoDuration;
  final String deviceName;
  final String androidVersion;
  final String appVersion;
  final String freeMemory;
  final String temperature;
  final String battery;
  final List<String> stepsToReproduce;
  final BugStatus status;
  final bool isReproduced;
  final int? githubIssueNumber;

  BugFinding copyWith({
    BugStatus? status,
    bool? isReproduced,
    int? githubIssueNumber,
  }) {
    return BugFinding(
      id: id,
      title: title,
      severity: severity,
      stepNumber: stepNumber,
      screenName: screenName,
      errorBanner: errorBanner,
      expected: expected,
      actual: actual,
      aiHypothesis: aiHypothesis,
      crashLog: crashLog,
      videoClipName: videoClipName,
      videoDuration: videoDuration,
      deviceName: deviceName,
      androidVersion: androidVersion,
      appVersion: appVersion,
      freeMemory: freeMemory,
      temperature: temperature,
      battery: battery,
      stepsToReproduce: stepsToReproduce,
      status: status ?? this.status,
      isReproduced: isReproduced ?? this.isReproduced,
      githubIssueNumber: githubIssueNumber ?? this.githubIssueNumber,
    );
  }
}

enum PossibleBugState { pending, confirmed, dismissed }

/// AI-flagged anomaly awaiting developer confirmation.
class PossibleBugFinding {
  const PossibleBugFinding({
    required this.id,
    required this.title,
    required this.confidencePercent,
    required this.expectedSummary,
    required this.actualSummary,
    required this.steps,
    this.state = PossibleBugState.pending,
  });

  final String id;
  final String title;
  final int confidencePercent;
  final String expectedSummary;
  final String actualSummary;
  final List<String> steps;
  final PossibleBugState state;

  PossibleBugFinding copyWith({PossibleBugState? state}) {
    return PossibleBugFinding(
      id: id,
      title: title,
      confidencePercent: confidencePercent,
      expectedSummary: expectedSummary,
      actualSummary: actualSummary,
      steps: steps,
      state: state ?? this.state,
    );
  }
}

/// Complete historical or newly executed test run record.
class TestRunRecord {
  const TestRunRecord({
    required this.id,
    required this.app,
    required this.dateLabel,
    required this.dateGroup,
    required this.modeLabel,
    required this.goal,
    required this.durationLabel,
    required this.stepsCompleted,
    required this.totalSteps,
    required this.screensFound,
    required this.bugs,
    required this.possibleBugs,
    required this.steps,
    this.blockedMessage,
    this.statusLabel = 'Completed',
    this.endReason,
  });

  final String id;
  final TargetApp app;
  final String dateLabel;
  final String dateGroup;
  final String modeLabel;
  final String goal;
  final String durationLabel;
  final int stepsCompleted;
  final int totalSteps;
  final int screensFound;
  final List<BugFinding> bugs;
  final List<PossibleBugFinding> possibleBugs;
  final List<TestStepRecord> steps;
  final String? blockedMessage;
  final String statusLabel;

  /// Why the test ended by itself, when it did.
  final String? endReason;

  int get bugCount => bugs.length;
  bool get hasCritical =>
      bugs.any((BugFinding b) => b.severity == BugSeverity.critical);
}

enum OverlayPreviewMode { running, bugFound, crashCaught, paused, finished }
