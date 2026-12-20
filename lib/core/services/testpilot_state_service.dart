import 'dart:async';

import 'package:get/get.dart';

import '../../shared/models/app_models.dart';
import '../../shared/widgets/tp_badges.dart';
import 'native_bridge_service.dart';
import 'storage_service.dart';

/// Central reactive application state service backing all TestPilot flows.
class TestPilotStateService extends GetxService {
  TestPilotStateService({
    required this.nativeBridge,
    required this.storageService,
  });

  final NativeBridgeService nativeBridge;
  final StorageService storageService;

  // Onboarding & Auth state
  final RxBool isLoggedIn = false.obs;
  final RxBool isGuestMode = true.obs;
  final RxBool keepLoggedIn = true.obs;
  final RxString userName = 'Riya Sharma'.obs;
  final RxString userEmail = 'riya@mail.com'.obs;
  final RxString pendingResetEmail = 'riya@mail.com'.obs;

  // Permissions state (14–17)
  final RxBool accessibilityEnabled = true.obs;
  final RxBool restrictedSettingsAllowed = true.obs;
  final RxBool overlayBubbleAllowed = false.obs;
  final RxBool screenRecordAllowed = true.obs;
  final RxBool notificationsAllowed = true.obs;
  final RxBool unrestrictedBattery = false.obs;
  final RxBool crashLogsGranted = false.obs;

  int get neededPermissionsDoneCount =>
      (accessibilityEnabled.value ? 1 : 0) +
      (restrictedSettingsAllowed.value ? 1 : 0) +
      (overlayBubbleAllowed.value ? 1 : 0);

  // On-device AI state (18, 55)
  final RxBool aiModelReady = true.obs;
  final RxBool aiModelDownloading = false.obs;
  final RxDouble aiDownloadProgress = 0.44.obs;
  final RxBool aiUseWifiOnly = true.obs;
  final RxBool visionChecksEnabled = true.obs;
  final RxInt deleteTestsOlderThanDays = 30.obs;
  final RxList<String> dismissedTips = <String>[].obs;
  Timer? _downloadTimer;

  // Installed / Target Apps (22)
  final RxList<TargetApp> installedApps = <TargetApp>[
    const TargetApp(
      id: 'app_buggyshop',
      name: 'BuggyShop',
      packageName: 'com.example.buggyshop',
      version: '1.0.3',
      isDebug: true,
      lastTestedLabel: 'Today',
      iconKey: 'shop',
    ),
    const TargetApp(
      id: 'app_fitpulse',
      name: 'FitPulse',
      packageName: 'in.fitpulse.app',
      version: '2.1.0',
      isDebug: true,
      lastTestedLabel: 'Dec 15',
      iconKey: 'fitness',
    ),
    const TargetApp(
      id: 'app_noteflow',
      name: 'NoteFlow',
      packageName: 'dev.noteflow.notes',
      version: '0.9.4',
      isDebug: false,
      lastTestedLabel: 'Dec 14',
      iconKey: 'notes',
    ),
    const TargetApp(
      id: 'app_splitwise',
      name: 'SplitWise Clone',
      packageName: 'com.hackathon.split',
      version: '0.4.0',
      isDebug: false,
      lastTestedLabel: 'Never',
      iconKey: 'wallet',
    ),
    const TargetApp(
      id: 'app_settings_sys',
      name: 'Android Settings',
      packageName: 'com.android.settings',
      version: '16',
      isDebug: false,
      isSystem: true,
      lastTestedLabel: 'Never',
      iconKey: 'system',
    ),
  ].obs;

  // New test setup draft (22–27)
  final Rx<TargetApp> selectedApp = const TargetApp(
    id: 'app_buggyshop',
    name: 'BuggyShop',
    packageName: 'com.example.buggyshop',
    version: '1.0.3',
    isDebug: true,
    lastTestedLabel: 'Today',
    iconKey: 'shop',
  ).obs;
  final RxBool followGoalMode = true.obs;
  final RxString goalText = 'Sign up, then add something to the cart'.obs;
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
  final Rx<TestAccountConfig> testAccount = const TestAccountConfig(
    emailOrUsername: 'test@buggyshop.in',
    password: 'Password123',
    tryWrongLogins: true,
  ).obs;
  final RxString appDescription =
      'A shopping app. People sign up, browse products, add to cart and check out.'
          .obs;
  final RxList<AppExpectation> expectations = <AppExpectation>[
    const AppExpectation(
      id: 'exp_1',
      text: 'After login, my name shows on Home',
      isEnabled: true,
      resultLabel: 'Passed',
    ),
    const AppExpectation(
      id: 'exp_2',
      text: 'Cart badge shows the number of items',
      isEnabled: true,
      resultLabel: 'Failed',
    ),
  ].obs;

  // Live test execution state (21, 28–36)
  final RxBool hasActiveTest = false.obs;
  final RxBool livePaused = false.obs;
  final RxBool liveCrashCaught = false.obs;
  final RxBool liveOtpPaused = false.obs;
  final RxInt liveStep = 23.obs;
  final RxInt liveTotalSteps = 50.obs;
  final RxInt liveScreensFound = 14.obs;
  final RxInt liveElapsedSeconds = 192.obs;
  final Rx<OverlayPreviewMode> overlayPreviewMode =
      OverlayPreviewMode.running.obs;
  Timer? _liveTimer;

  // Replay state (43–45)
  final RxInt replayStep = 4.obs;
  final RxBool replayRunning = false.obs;
  final RxBool replayReproduced = true.obs;

  // GitHub integration state (50–53)
  final RxBool githubConnected = false.obs;
  final RxString githubUsername = 'riya-dev'.obs;
  final RxList<String> githubRepos = <String>[
    'riya-dev/buggyshop',
    'riya-dev/fitpulse-android',
  ].obs;
  final RxString selectedGithubRepo = 'riya-dev/buggyshop'.obs;
  final RxInt nextGithubIssueNumber = 42.obs;

  // Historical & active runs (19, 20, 37–41, 46–48, 54)
  final RxList<TestRunRecord> testRuns = <TestRunRecord>[].obs;
  final RxString selectedRunId = 'run_1'.obs;
  final RxString selectedBugId = 'bug_1'.obs;

  @override
  void onInit() {
    super.onInit();
    _seedDemoHistory();
  }

  @override
  void onClose() {
    _downloadTimer?.cancel();
    _liveTimer?.cancel();
    super.onClose();
  }

  void _seedDemoHistory() {
    if (testRuns.isNotEmpty) return;

    const buggyShop = TargetApp(
      id: 'app_buggyshop',
      name: 'BuggyShop',
      packageName: 'com.example.buggyshop',
      version: '1.0.3',
      isDebug: true,
      lastTestedLabel: 'Today',
      iconKey: 'shop',
    );
    const buggyShopPrev = TargetApp(
      id: 'app_buggyshop_prev',
      name: 'BuggyShop',
      packageName: 'com.example.buggyshop',
      version: '1.0.2',
      isDebug: true,
      lastTestedLabel: 'Yesterday',
      iconKey: 'shop',
    );
    const fitPulse = TargetApp(
      id: 'app_fitpulse',
      name: 'FitPulse',
      packageName: 'in.fitpulse.app',
      version: '2.1.0',
      isDebug: true,
      lastTestedLabel: 'Dec 15',
      iconKey: 'fitness',
    );
    const noteFlow = TargetApp(
      id: 'app_noteflow',
      name: 'NoteFlow',
      packageName: 'dev.noteflow.notes',
      version: '0.9.4',
      isDebug: false,
      lastTestedLabel: 'Dec 14',
      iconKey: 'notes',
    );

    const sampleBugs = <BugFinding>[
      BugFinding(
        id: 'bug_1',
        title: 'Crash on a 70-letter name in Create account',
        severity: BugSeverity.critical,
        stepNumber: 23,
        screenName: 'Create account',
        errorBanner: 'BuggyShop keeps stopping',
        expected: 'A validation message or the next screen',
        actual: 'The app closed ("BuggyShop keeps stopping")',
        aiHypothesis:
            'The name field appears to pass an unchecked string directly into a local database column capped at 60 characters, throwing an unhandled SQLiteException on submit.',
        crashLog:
            'FATAL EXCEPTION: main\nProcess: com.example.buggyshop, PID: 18422\nandroid.database.sqlite.SQLiteConstraintException: length > 60\n  at com.example.buggyshop.Signup.submit(Signup.kt:42)',
        videoClipName: 'bug_23_crash.mp4',
        videoDuration: '0:13',
        deviceName: 'iQOO 16',
        androidVersion: 'Android 17',
        appVersion: '1.0.3 (debug)',
        freeMemory: '5.2 GB',
        temperature: '38 °C',
        battery: '61%',
        stepsToReproduce: <String>[
          'Open BuggyShop',
          'Log in with the test account',
          'Tap Create account',
          'Type a 70-letter name into Full name',
          'Tap Continue',
        ],
      ),
      BugFinding(
        id: 'bug_2',
        title: 'Continue does nothing on Phone number',
        severity: BugSeverity.high,
        stepNumber: 44,
        screenName: 'Phone number',
        errorBanner: 'No response after 3 taps',
        expected: 'Advances to verification or shows format error',
        actual: 'Button remains idle after entering +91 9876543210',
        aiHypothesis:
            'Click handler appears gated on an uninitialized country code state when the prefix is typed manually.',
        crashLog:
            'W/InputEventReceiver: App did not trigger navigation within 3000ms of tap on btn_continue',
        videoClipName: 'bug_44_stuck.mp4',
        videoDuration: '0:09',
        deviceName: 'iQOO 16',
        androidVersion: 'Android 17',
        appVersion: '1.0.3 (debug)',
        freeMemory: '5.2 GB',
        temperature: '38 °C',
        battery: '60%',
        stepsToReproduce: <String>[
          'Open BuggyShop',
          'Navigate to Phone number',
          'Enter +91 9876543210',
          'Tap Continue',
        ],
      ),
      BugFinding(
        id: 'bug_3',
        title: '"null" shown on the profile screen',
        severity: BugSeverity.medium,
        stepNumber: 31,
        screenName: 'Profile',
        errorBanner: 'Literal "null" text rendered',
        expected: 'Placeholder or empty state when bio is unset',
        actual: 'Displays literal string "null" below avatar',
        aiHypothesis:
            'String interpolation formats a nullable displayBio property directly without a fallback.',
        crashLog: 'I/TestPilotOracle: Unexpected literal "null" text node in Profile',
        videoClipName: 'bug_31_null.mp4',
        videoDuration: '0:08',
        deviceName: 'iQOO 16',
        androidVersion: 'Android 17',
        appVersion: '1.0.3 (debug)',
        freeMemory: '5.2 GB',
        temperature: '37 °C',
        battery: '61%',
        stepsToReproduce: <String>[
          'Open BuggyShop',
          'Tap Profile tab',
          'Inspect user bio line',
        ],
      ),
      BugFinding(
        id: 'bug_4',
        title: 'Product subtitle clipped on small width',
        severity: BugSeverity.low,
        stepNumber: 12,
        screenName: 'Shop',
        errorBanner: 'Text truncation overlap',
        expected: 'Ellipsized single-line subtitle',
        actual: 'Price badge overlaps second line on 360dp width',
        aiHypothesis:
            'Row container lacks Expanded wrapper around title column.',
        crashLog: 'I/TestPilotOracle: Bounds intersection detected on Shop card #2',
        videoClipName: 'bug_12_clip.mp4',
        videoDuration: '0:06',
        deviceName: 'iQOO 16',
        androidVersion: 'Android 17',
        appVersion: '1.0.3 (debug)',
        freeMemory: '5.3 GB',
        temperature: '36 °C',
        battery: '62%',
        stepsToReproduce: <String>[
          'Open BuggyShop',
          'Open Shop catalog',
          'Scroll to Water bottle row',
        ],
      ),
      BugFinding(
        id: 'bug_5',
        title: 'Back button exits Checkout instead of returning to Cart',
        severity: BugSeverity.medium,
        stepNumber: 38,
        screenName: 'Checkout',
        errorBanner: 'Unexpected back stack exit',
        expected: 'Returns to Cart screen',
        actual: 'Navigates to Home tab and clears draft selection',
        aiHypothesis:
            'Checkout route replaces Cart instead of pushing onto stack.',
        crashLog: 'I/TestPilotNav: Pop from Checkout landed on Home instead of Cart',
        videoClipName: 'bug_38_back.mp4',
        videoDuration: '0:11',
        deviceName: 'iQOO 16',
        androidVersion: 'Android 17',
        appVersion: '1.0.3 (debug)',
        freeMemory: '5.2 GB',
        temperature: '38 °C',
        battery: '60%',
        stepsToReproduce: <String>[
          'Open BuggyShop',
          'Add Canvas bag to Cart',
          'Tap Checkout',
          'Press system Back',
        ],
      ),
    ];

    const samplePossible = <PossibleBugFinding>[
      PossibleBugFinding(
        id: 'poss_1',
        title: "Cart badge didn't change",
        confidencePercent: 80,
        expectedSummary: 'Cart badge goes from 0 to 1',
        actualSummary: 'Cart badge stayed at 0',
        steps: <String>[
          'Open BuggyShop',
          'Open Shop',
          'Tap Add on Canvas bag',
          'Check top-right cart icon badge',
        ],
      ),
    ];

    const sampleSteps = <TestStepRecord>[
      TestStepRecord(
        stepNumber: 23,
        timestamp: '03:12',
        actionLabel: 'Type 70-letter name · Full name',
        screenName: 'Create account',
        detail: 'Typing a 70-letter name into Full name',
        status: StepStatus.crash,
      ),
      TestStepRecord(
        stepNumber: 22,
        timestamp: '03:08',
        actionLabel: 'Tap · "Create account"',
        screenName: 'Welcome',
        detail: 'Opened Create account form',
      ),
      TestStepRecord(
        stepNumber: 21,
        timestamp: '02:58',
        actionLabel: 'Tap · "Sign up"',
        screenName: 'Login',
        detail: 'Navigated from Login to Sign up',
      ),
      TestStepRecord(
        stepNumber: 20,
        timestamp: '02:49',
        actionLabel: 'Open BuggyShop',
        screenName: 'Home',
        detail: 'Launched target app',
      ),
    ];

    testRuns.assignAll(<TestRunRecord>[
      const TestRunRecord(
        id: 'run_1',
        app: buggyShop,
        dateLabel: 'Today 11:20',
        dateGroup: 'Today',
        modeLabel: 'Goal',
        goal: 'Sign up, add to cart',
        durationLabel: '4 min 12 s',
        stepsCompleted: 50,
        totalSteps: 50,
        screensFound: 14,
        bugs: sampleBugs,
        possibleBugs: samplePossible,
        steps: sampleSteps,
        blockedMessage: 'Goal blocked at step 9: Continue did nothing',
      ),
      TestRunRecord(
        id: 'run_2',
        app: buggyShopPrev,
        dateLabel: 'Yesterday',
        dateGroup: 'Yesterday',
        modeLabel: 'Explore',
        goal: 'Explore everything',
        durationLabel: '11 min 04 s',
        stepsCompleted: 150,
        totalSteps: 150,
        screensFound: 22,
        bugs: sampleBugs,
        possibleBugs: const <PossibleBugFinding>[],
        steps: sampleSteps,
      ),
      const TestRunRecord(
        id: 'run_3',
        app: fitPulse,
        dateLabel: 'Dec 15',
        dateGroup: 'Dec 15',
        modeLabel: 'Explore',
        goal: 'Explore everything',
        durationLabel: '3 min 48 s',
        stepsCompleted: 50,
        totalSteps: 50,
        screensFound: 14,
        bugs: <BugFinding>[],
        possibleBugs: <PossibleBugFinding>[],
        steps: sampleSteps,
      ),
      TestRunRecord(
        id: 'run_4',
        app: noteFlow,
        dateLabel: 'Dec 14',
        dateGroup: 'Dec 15',
        modeLabel: 'Explore',
        goal: 'Explore everything',
        durationLabel: '5 min 15 s',
        stepsCompleted: 50,
        totalSteps: 50,
        screensFound: 11,
        bugs: sampleBugs.take(2).toList(),
        possibleBugs: const <PossibleBugFinding>[],
        steps: sampleSteps,
      ),
    ]);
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
    liveStep.value = 23;
    liveTotalSteps.value = stepBudget.value;
    liveScreensFound.value = 14;
    liveElapsedSeconds.value = 192;
    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!hasActiveTest.value || livePaused.value || liveOtpPaused.value) {
        return;
      }
      liveElapsedSeconds.value += 2;
      if (liveStep.value < liveTotalSteps.value) {
        liveStep.value += 1;
      }
    });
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
      );
    }
    return issueNum;
  }

  void clearHistory() {
    testRuns.clear();
    hasActiveTest.value = false;
  }

  void restoreDemoHistory() {
    testRuns.clear();
    _seedDemoHistory();
  }
}
