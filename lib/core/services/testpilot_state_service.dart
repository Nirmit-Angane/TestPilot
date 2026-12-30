import 'dart:async';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../engine/safety/credential_masker.dart';
import '../../engine/session_loop.dart';
import '../database/testpilot_database.dart';
import '../models/qa_models.dart';
import 'native_bridge_service.dart';
import 'storage_service.dart';

/// Central reactive application state service backing all TestPilot flows.
class TestPilotStateService extends GetxService {
  TestPilotStateService({
    required this.nativeBridge,
    required this.storageService,
    TestPilotDatabase? database,
  }) : _database = database ?? TestPilotDatabase();

  final NativeBridgeService nativeBridge;
  final StorageService storageService;
  final TestPilotDatabase _database;

  // Onboarding & Auth state
  final RxBool isLoggedIn = false.obs;
  final RxBool isGuestMode = true.obs;
  final RxBool keepLoggedIn = true.obs;
  final RxString userName = ''.obs;
  final RxString userEmail = ''.obs;
  final RxString pendingResetEmail = ''.obs;

  // Permissions state (14–17)
  final RxBool accessibilityEnabled = false.obs;

  static const String _prefPreferCloudAiKey = 'ai_prefer_cloud';
  static const String _prefAuthorizedAppsKey = 'authorized_apps';

  /// Packages the user said they own or may test. Remembered per app.
  final RxSet<String> authorizedApps = <String>{}.obs;

  Future<void> setAppAuthorized(String packageName, bool allowed) async {
    allowed
        ? authorizedApps.add(packageName)
        : authorizedApps.remove(packageName);
    try {
      final prefs = storageService.preferences ??
          await SharedPreferences.getInstance();
      await prefs.setStringList(
        _prefAuthorizedAppsKey,
        authorizedApps.toList(),
      );
    } catch (_) {
      // Ignore in host tests if preferences plugin is unavailable.
    }
  }

  // On-device / cloud AI state (18, 55)
  final RxBool aiModelReady = true.obs;
  final RxBool aiModelDownloading = false.obs;
  final RxDouble aiDownloadProgress = 0.0.obs;
  final RxBool preferCloudAi = false.obs;
  final RxBool visionChecksEnabled = true.obs;
  final RxInt deleteTestsOlderThanDays = 30.obs;
  final RxList<String> dismissedTips = <String>[].obs;
  Timer? _downloadTimer;

  // Real installed / target apps loaded from Android PackageManager
  final RxList<TargetApp> installedApps = <TargetApp>[].obs;
  final RxBool isLoadingInstalledApps = false.obs;

  // New test setup draft (22–27)
  final Rx<TargetApp> selectedApp = const TargetApp(
    id: '',
    name: 'No app selected',
    packageName: '',
    version: '',
    isDebug: false,
  ).obs;
  final RxBool followGoalMode = true.obs;
  final RxString goalText = ''.obs;
  final RxInt stepBudget = 50.obs;
  final RxList<String> neverTapWords = <String>[
    'Pay',
    'Buy',
    'Delete account',
    'Send',
    'Call',
    'Logout',
  ].obs;
  final RxBool tryTrickyInputs = true.obs;
  final RxBool rotationTest = false.obs;
  final Rx<TestAccountConfig> testAccount = const TestAccountConfig().obs;

  // Live test execution state (21, 28–36)
  final RxBool hasActiveTest = false.obs;
  final RxBool livePaused = false.obs;
  final RxBool liveCrashCaught = false.obs;
  final RxBool liveOtpPaused = false.obs;
  final RxInt liveStep = 0.obs;
  final RxInt liveTotalSteps = 50.obs;
  final RxInt liveScreensFound = 0.obs;
  final RxInt liveElapsedSeconds = 0.obs;
  final Rx<OverlayPreviewMode> overlayPreviewMode =
      OverlayPreviewMode.running.obs;
  Timer? _liveTimer;

  // Replay state (43–45)
  final RxInt replayStep = 1.obs;
  final RxBool replayRunning = false.obs;
  final RxBool replayReproduced = false.obs;

  // GitHub integration state (50–53)
  final RxBool githubConnected = false.obs;
  final RxString githubUsername = ''.obs;
  final RxList<String> githubRepos = <String>[].obs;
  final RxString selectedGithubRepo = ''.obs;
  final RxInt nextGithubIssueNumber = 1.obs;

  // Real executed & persisted runs (empty until user runs a test)
  final RxList<TestRunRecord> testRuns = <TestRunRecord>[].obs;
  final RxMap<String, TestSession> sessionsById = <String, TestSession>{}.obs;
  final RxString selectedRunId = ''.obs;
  final RxString selectedBugId = ''.obs;

  /// Masker for the saved test account.
  CredentialMasker get credentialMasker => CredentialMasker(
    secrets: <String>[testAccount.value.password],
    identities: <String>[testAccount.value.emailOrUsername.trim()],
  );

  @override
  void onInit() {
    super.onInit();
    unawaited(refreshPermissions());
    unawaited(_loadAiPreference());
    unawaited(loadPersistedRuns());
  }

  Future<void> _loadAiPreference() async {
    try {
      final prefs = storageService.preferences ??
          await SharedPreferences.getInstance();
      authorizedApps.addAll(
        prefs.getStringList(_prefAuthorizedAppsKey) ?? const <String>[],
      );
      final saved = prefs.getBool(_prefPreferCloudAiKey);
      if (saved != null) {
        preferCloudAi.value = saved;
      }
    } catch (_) {
      // Ignore in host tests if preferences plugin is unavailable.
    }
  }

  /// Toggles whether TestPilot prefers cloud-based AI over on-device Gemma 4.
  Future<void> setPreferCloudAi(bool useCloud) async {
    preferCloudAi.value = useCloud;
    try {
      final prefs = storageService.preferences ??
          await SharedPreferences.getInstance();
      await prefs.setBool(_prefPreferCloudAiKey, useCloud);
    } catch (_) {
      // Ignore in host tests if preferences plugin is unavailable.
    }
  }

  @override
  void onClose() {
    _downloadTimer?.cancel();
    _liveTimer?.cancel();
    super.onClose();
  }

  /// Loads real user-executed sessions persisted in SQLite on startup.
  Future<void> loadPersistedRuns() async {
    try {
      // Older builds saved demo runs; do not show them.
      final sessions = (await _database.loadAllSessions())
          .where((TestSession s) => !s.isDemoMode)
          .toList();
      if (sessions.isEmpty) return;

      final records = <TestRunRecord>[];
      for (final session in sessions) {
        sessionsById[session.id] = session;
        records.add(_sessionToRunRecord(session));
      }
      testRuns.assignAll(records);
      if (selectedRunId.value.isEmpty && records.isNotEmpty) {
        selectedRunId.value = records.first.id;
      }
    } catch (_) {
      // Ignore in host widget tests where sqflite plugin is unavailable.
    }
  }

  /// Reads the real Accessibility switch from Android.
  Future<void> refreshPermissions() async {
    try {
      accessibilityEnabled.value = await nativeBridge.isServiceEnabled();
    } on NativeBridgeException {
      accessibilityEnabled.value = false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await nativeBridge.openAccessibilitySettings();
    } on NativeBridgeException {
      Get.snackbar(
        'Could not open settings',
        'Open Android Settings, then Accessibility.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /// Queries Android `PackageManager` for launchable installed apps.
  Future<void> refreshInstalledApps() async {
    isLoadingInstalledApps.value = true;
    try {
      final rawList = await nativeBridge.listInstalledApps().timeout(
            const Duration(seconds: 3),
          );
      final testedByPkg = <String, String>{};
      for (final run in testRuns) {
        testedByPkg.putIfAbsent(run.app.packageName, () => run.dateLabel);
      }
      final apps = rawList
          .map((Map<String, dynamic> item) {
            final pkg = item['packageName']?.toString() ?? '';
            final name = item['appName']?.toString() ?? pkg;
            final version = item['versionName']?.toString() ?? '1.0.0';
            final isDebug = item['isDebug'] == true;
            final isSystem = item['isSystem'] == true;
            return TargetApp(
              id: pkg,
              name: name,
              packageName: pkg,
              version: version,
              isDebug: isDebug,
              isSystem: isSystem,
              lastTestedLabel: testedByPkg[pkg] ?? 'Never',
              iconKey: 'app',
            );
          })
          .where((TargetApp app) => app.packageName.isNotEmpty)
          .toList()
        ..sort((TargetApp a, TargetApp b) =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      installedApps.assignAll(apps);
    } on NativeBridgeException {
      // Keep current list on host tests where native channel isn't attached.
    } on TimeoutException {
      // Avoid spinning forever if platform channel does not respond.
    } finally {
      isLoadingInstalledApps.value = false;
    }
  }

  /// Inserts or updates a real [TestSession] into Home & History state.
  void upsertRunFromSession(TestSession session, {String? blockedMessage}) {
    sessionsById[session.id] = session;
    final record = _sessionToRunRecord(session, blockedMessage: blockedMessage);

    final idx = testRuns.indexWhere((TestRunRecord r) => r.id == record.id);
    if (idx >= 0) {
      testRuns[idx] = record;
    } else {
      testRuns.insert(0, record);
    }
    selectedRunId.value = record.id;
    if (record.bugs.isNotEmpty) {
      selectedBugId.value = record.bugs.first.id;
    }

    // Update lastTestedLabel on matching installed app entry if present.
    final appIdx = installedApps.indexWhere(
      (TargetApp a) => a.packageName == record.app.packageName,
    );
    if (appIdx >= 0) {
      final existing = installedApps[appIdx];
      installedApps[appIdx] = TargetApp(
        id: existing.id,
        name: existing.name,
        packageName: existing.packageName,
        version: existing.version,
        isDebug: existing.isDebug,
        isSystem: existing.isSystem,
        lastTestedLabel: record.dateLabel,
        iconKey: existing.iconKey,
      );
    }
  }

  TestSession? sessionForRun(String runId) => sessionsById[runId];

  TestRunRecord _sessionToRunRecord(
    TestSession session, {
    String? blockedMessage,
  }) {
    final now = DateTime.now();
    final started = session.startedAt;
    final sameDay = started.year == now.year &&
        started.month == now.month &&
        started.day == now.day;
    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday = started.year == yesterday.year &&
        started.month == yesterday.month &&
        started.day == yesterday.day;

    final hh = started.hour.toString().padLeft(2, '0');
    final mm = started.minute.toString().padLeft(2, '0');
    final dateGroup = sameDay
        ? 'Today'
        : (isYesterday ? 'Yesterday' : '${started.month}/${started.day}');
    final dateLabel = sameDay ? 'Today $hh:$mm' : '$dateGroup $hh:$mm';

    final ended = session.endedAt ?? DateTime.now();
    final totalSec = ended.difference(started).inSeconds.clamp(0, 86400);
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    final durationLabel = mins > 0 ? '$mins min $secs s' : '$secs s';

    final distinctScreens = session.steps
        .map((TestStep s) => s.screenName.trim())
        .where((String s) => s.isNotEmpty && s != '—' && s != 'TestPilot')
        .toSet()
        .length;

    final mappedBugs = session.bugs.map((BugReport b) {
      final sev = switch (b.severity.toLowerCase()) {
        'critical' => BugSeverity.critical,
        'high' => BugSeverity.high,
        'low' => BugSeverity.low,
        _ => BugSeverity.medium,
      };
      final tsSec = b.videoTimestamp?.round() ?? 0;
      final vidMin = tsSec ~/ 60;
      final vidRem = (tsSec % 60).toString().padLeft(2, '0');
      return BugFinding(
        id: b.id,
        title: b.title,
        severity: sev,
        stepNumber: b.reproductionSteps.length,
        screenName: b.screenName.isNotEmpty ? b.screenName : 'Unknown',
        errorBanner: b.description,
        expected: b.expectedResult,
        actual: b.actualResult,
        aiHypothesis: b.verificationStatus,
        videoClipName: session.evidence
                .firstWhereOrNull((TestEvidence e) =>
                    e.bugId == b.id && e.kind == 'video')
                ?.filePath ??
            '',
        videoDuration: '$vidMin:$vidRem',
        deviceName: 'Android Device',
        androidVersion: session.environment,
        appVersion: session.app.versionName,
        freeMemory: '—',
        temperature: '—',
        battery: '—',
        stepsToReproduce: b.reproductionSteps,
      );
    }).toList();

    final mappedSteps = session.steps.reversed.map((TestStep st) {
      final m = (st.timestampSeconds ~/ 60).toString().padLeft(2, '0');
      final s = (st.timestampSeconds % 60).toString().padLeft(2, '0');
      final status = switch (st.status.toLowerCase()) {
        'failed' => StepStatus.crash,
        'warning' || 'blocked' => StepStatus.warning,
        'running' || 'started' => StepStatus.running,
        _ => StepStatus.passed,
      };
      return TestStepRecord(
        stepNumber: st.stepNumber,
        timestamp: '$m:$s',
        actionLabel: st.action,
        screenName: st.screenName,
        detail: st.detail,
        status: status,
      );
    }).toList();

    // Older builds saved a run that never started as 'failed' with no steps.
    final neverStarted =
        session.status == 'not_run' ||
        (session.status == 'failed' && session.steps.isEmpty);
    final endReason =
        session.status == endNothingNew || session.status == endStepLimit
        ? session.status
        : null;
    final statusLabel = neverStarted
        ? 'Did not run'
        : endReason != null ? 'Completed' : switch (session.status.toLowerCase()) {
      'completed' => 'Completed',
      'stopped' => 'Stopped',
      'failed' => 'Failed',
      'running' => 'Running',
      _ => session.status,
    };

    return TestRunRecord(
      id: session.id,
      app: TargetApp(
        id: session.app.packageName,
        name: session.app.appName,
        packageName: session.app.packageName,
        version: session.app.versionName,
        isDebug: true,
        lastTestedLabel: dateLabel,
      ),
      dateLabel: dateLabel,
      dateGroup: dateGroup,
      modeLabel: session.scenarios.isNotEmpty
          ? 'AI Plan'
          : (session.objective.trim().isNotEmpty ? 'Goal' : session.depth.label),
      goal: session.objective.trim().isNotEmpty
          ? session.objective.trim()
          : 'Autonomous exploration',
      durationLabel: durationLabel,
      stepsCompleted: session.steps.length,
      totalSteps: session.depth.maxSteps,
      screensFound: distinctScreens,
      bugs: mappedBugs,
      possibleBugs: const <PossibleBugFinding>[],
      steps: mappedSteps,
      blockedMessage: blockedMessage ??
          (session.status.toLowerCase() == 'failed'
              ? 'Test run ended with an error.'
              : null),
      statusLabel: statusLabel,
      endReason: endReason,
    );
  }

  TestRunRecord? get activeReportRun {
    if (testRuns.isEmpty) return null;
    return testRuns.firstWhereOrNull(
          (TestRunRecord r) => r.id == selectedRunId.value,
        ) ??
        testRuns.first;
  }

  BugFinding? get activeBug {
    final run = activeReportRun;
    if (run == null || run.bugs.isEmpty) return null;
    return run.bugs.firstWhereOrNull(
          (BugFinding b) => b.id == selectedBugId.value,
        ) ??
        run.bugs.first;
  }

  void startAiDownload() {
    if (aiModelDownloading.value) return;
    aiModelReady.value = false;
    aiModelDownloading.value = true;
    _downloadTimer?.cancel();
    _downloadTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) {
      final next = aiDownloadProgress.value + 0.08;
      if (next >= 1.0) {
        aiDownloadProgress.value = 1.0;
        aiModelDownloading.value = false;
        aiModelReady.value = true;
        timer.cancel();
      } else {
        aiDownloadProgress.value = next;
      }
    });
  }

  void pauseAiDownload() {
    _downloadTimer?.cancel();
    aiModelDownloading.value = false;
  }

  void startLiveTest() {
    hasActiveTest.value = true;
    livePaused.value = false;
    liveCrashCaught.value = false;
    liveOtpPaused.value = false;
    liveStep.value = 0;
    liveTotalSteps.value = stepBudget.value;
    liveScreensFound.value = 0;
    liveElapsedSeconds.value = 0;
  }

  void toggleLivePause() {
    livePaused.value = !livePaused.value;
  }

  void stopLiveTest() {
    _liveTimer?.cancel();
    hasActiveTest.value = false;
    livePaused.value = false;
    liveOtpPaused.value = false;
  }

  void updateBugStatus(String bugId, BugStatus status) {
    final runIdx = testRuns.indexWhere(
      (TestRunRecord r) => r.id == selectedRunId.value,
    );
    if (runIdx == -1) return;
    final run = testRuns[runIdx];
    final updatedBugs = run.bugs
        .map(
          (BugFinding b) => b.id == bugId ? b.copyWith(status: status) : b,
        )
        .toList();
    testRuns[runIdx] = TestRunRecord(
      id: run.id,
      app: run.app,
      dateLabel: run.dateLabel,
      dateGroup: run.dateGroup,
      modeLabel: run.modeLabel,
      goal: run.goal,
      durationLabel: run.durationLabel,
      stepsCompleted: run.stepsCompleted,
      totalSteps: run.totalSteps,
      screensFound: run.screensFound,
      bugs: updatedBugs,
      possibleBugs: run.possibleBugs,
      steps: run.steps,
      blockedMessage: run.blockedMessage,
      statusLabel: run.statusLabel,
      endReason: run.endReason,
    );
  }

  void markBugReproduced(String bugId) {
    final runIdx = testRuns.indexWhere(
      (TestRunRecord r) => r.id == selectedRunId.value,
    );
    if (runIdx == -1) return;
    final run = testRuns[runIdx];
    final updatedBugs = run.bugs
        .map(
          (BugFinding b) => b.id == bugId ? b.copyWith(isReproduced: true) : b,
        )
        .toList();
    testRuns[runIdx] = TestRunRecord(
      id: run.id,
      app: run.app,
      dateLabel: run.dateLabel,
      dateGroup: run.dateGroup,
      modeLabel: run.modeLabel,
      goal: run.goal,
      durationLabel: run.durationLabel,
      stepsCompleted: run.stepsCompleted,
      totalSteps: run.totalSteps,
      screensFound: run.screensFound,
      bugs: updatedBugs,
      possibleBugs: run.possibleBugs,
      steps: run.steps,
      blockedMessage: run.blockedMessage,
      statusLabel: run.statusLabel,
      endReason: run.endReason,
    );
  }

  int fileBugOnGithub(String bugId) {
    final issueNum = nextGithubIssueNumber.value;
    nextGithubIssueNumber.value = issueNum + 1;
    final runIdx = testRuns.indexWhere(
      (TestRunRecord r) => r.id == selectedRunId.value,
    );
    if (runIdx != -1) {
      final run = testRuns[runIdx];
      final updatedBugs = run.bugs
          .map(
            (BugFinding b) =>
                b.id == bugId ? b.copyWith(githubIssueNumber: issueNum) : b,
          )
          .toList();
      testRuns[runIdx] = TestRunRecord(
        id: run.id,
        app: run.app,
        dateLabel: run.dateLabel,
        dateGroup: run.dateGroup,
        modeLabel: run.modeLabel,
        goal: run.goal,
        durationLabel: run.durationLabel,
        stepsCompleted: run.stepsCompleted,
        totalSteps: run.totalSteps,
        screensFound: run.screensFound,
        bugs: updatedBugs,
        possibleBugs: run.possibleBugs,
        steps: run.steps,
        blockedMessage: run.blockedMessage,
        statusLabel: run.statusLabel,
        endReason: run.endReason,
      );
    }
    return issueNum;
  }

  Future<void> clearHistory() async {
    testRuns.clear();
    sessionsById.clear();
    selectedRunId.value = '';
    selectedBugId.value = '';
    hasActiveTest.value = false;
    try {
      await _database.deleteAllSessions();
    } catch (_) {
      // Ignore on host tests without sqflite plugin.
    }
  }
}
