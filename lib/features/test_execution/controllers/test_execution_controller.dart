import 'dart:async';

import 'package:get/get.dart';

import '../../../core/database/testpilot_database.dart';
import '../../../core/models/qa_models.dart';
import '../../../core/services/native_bridge_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../engine/ai/ai_service.dart';
import '../../../engine/explorer/input_factory.dart';
import '../../../engine/safety/credential_masker.dart';
import '../../../engine/session_loop.dart';
import '../../../shared/models/app_models.dart';
import '../../ai_planner/services/groq_ai_provider.dart';
import '../../ai_planner/services/on_device_ai_provider.dart';
import '../../ai_planner/validators/safety_guard.dart';
import '../../ai_setup/services/model_manager_service.dart';

/// Coordinates real native test execution via `testpilot/native` &
/// `testpilot/events` and persists session outcomes to SQLite.
class TestExecutionController extends GetxController {
  /// The status `SessionLoop` reports when it pauses on an OTP screen.
  static const String otpStatus = 'Paused (OTP required)';

  TestExecutionController({
    required this.nativeBridge,
    required this.database,
  });

  final NativeBridgeService nativeBridge;
  final TestPilotDatabase database;

  final RxBool isRunning = false.obs;
  final RxBool isPaused = false.obs;
  final RxBool isRecording = false.obs;
  final RxBool isDemoMode = false.obs;
  final RxString sessionId = ''.obs;
  final RxString sessionStatus = 'Idle'.obs;
  final RxString targetAppName = ''.obs;
  final RxString currentScreen = '—'.obs;
  final RxString currentAction = ''.obs;
  final RxInt completedSteps = 0.obs;

  /// Actions really done on the tested app; log lines do not count.
  final RxInt realActions = 0.obs;
  final RxInt completedTestCases = 0.obs;
  final RxInt failedTestCases = 0.obs;
  final RxInt discoveredBugs = 0.obs;
  final RxInt elapsedSeconds = 0.obs;
  final RxnString endReason = RxnString();
  final RxnString errorMessage = RxnString();

  /// Platform code of [errorMessage], e.g. `accessibility_disabled`.
  final RxnString errorCode = RxnString();

  /// Starts the last requested test again.
  Future<void> Function()? retry;
  final RxnString recordedVideoPath = RxnString();

  final RxList<TestStep> timelineSteps = <TestStep>[].obs;
  final RxList<BugReport> bugs = <BugReport>[].obs;
  final RxList<TestEvidence> evidence = <TestEvidence>[].obs;
  final RxList<String> a11yIssues = <String>[].obs;
  final RxList<String> aiObservations = <String>[].obs;

  StreamSubscription<NativeEvent>? _eventSub;
  Timer? _elapsedTimer;
  TestSession? _activeSession;
  SessionLoop? _sessionLoop;

  /// Hides the test account in this session's steps, bugs and saved report.
  CredentialMasker _masker = const CredentialMasker();

  CredentialMasker _sessionMasker() {
    return Get.isRegistered<TestPilotStateService>()
        ? Get.find<TestPilotStateService>().credentialMasker
        : const CredentialMasker();
  }

  TestSession? get activeSession => _activeSession;

  /// True from the moment Start is pressed until the test is over.
  bool get isBusy => _starting || isRunning.value;
  bool _starting = false;

  @override
  void onClose() {
    _sessionLoop?.stop();
    _eventSub?.cancel();
    _elapsedTimer?.cancel();
    super.onClose();
  }

  /// Starts a real native test session over `testpilot/native` and subscribes
  /// to `testpilot/events`. Never fakes native success if the plugin fails.
  Future<void> startTestSession({
    ApkMetadata? app,
    String objective = '',
    TestDepth depth = TestDepth.quick,
    List<TestCategory> categories = const <TestCategory>[],
    List<TestScenario> scenarios = const <TestScenario>[],
    String additionalInstructions = '',
  }) async {
    // One test at a time: two loops would tap the phone at once.
    if (isBusy) return;
    _starting = true;
    retry = () => startTestSession(
      app: app,
      objective: objective,
      depth: depth,
      categories: categories,
      scenarios: scenarios,
      additionalInstructions: additionalInstructions,
    );
    final resolvedApp = app ??
        const ApkMetadata(
          filePath: '',
          fileSizeBytes: 0,
          appName: 'Target App',
          packageName: 'com.example.target',
          versionName: '1.0.0',
          versionCode: 1,
          minSdk: 30,
          isInstalled: false,
        );

    final id = 'sess_${DateTime.now().millisecondsSinceEpoch}';
    _resetState(id: id, appName: resolvedApp.appName, demo: false);
    _masker = _sessionMasker();

    _activeSession = TestSession(
      id: id,
      app: resolvedApp,
      objective: _masker.mask(objective),
      depth: depth,
      categories: categories,
      additionalInstructions: _masker.mask(additionalInstructions),
      environment: 'Android API 30+',
      status: 'running',
      startedAt: DateTime.now(),
      scenarios: scenarios,
      steps: const <TestStep>[],
      bugs: const <BugReport>[],
      evidence: const <TestEvidence>[],
      isDemoMode: false,
    );

    _listenToNativeEvents();

    try {
      // Request MediaProjection recording while MainActivity is foregrounded.
      try {
        if (await nativeBridge.isServiceEnabled()) {
          await nativeBridge.startRecording();
          isRecording.value = true;
          await Future<void>.delayed(const Duration(milliseconds: 350));
        }
      } on NativeBridgeException catch (e) {
        if (e.code == 'recording_denied') {
          _appendTimelineStep(
            action: 'Screen recording skipped (permission denied)',
            screenName: 'TestPilot',
            status: 'warning',
          );
        }
      }

      await nativeBridge.startTestSession(<String, Object?>{
        'sessionId': id,
        'appName': resolvedApp.appName,
        'packageName': resolvedApp.packageName,
        'objective': objective,
        'maxSteps': depth.maxSteps,
      });
      isRunning.value = true;
      sessionStatus.value = 'Running';
      if (Get.isRegistered<TestPilotStateService>()) {
        final appState = Get.find<TestPilotStateService>();
        appState.selectedApp.value = TargetApp(
          id: resolvedApp.packageName,
          name: resolvedApp.appName,
          packageName: resolvedApp.packageName,
          version: resolvedApp.versionName,
          isDebug: true,
        );
        appState.goalText.value = objective;
        appState.hasActiveTest.value = true;
        appState.liveStep.value = 0;
        appState.liveTotalSteps.value = depth.maxSteps;
        appState.liveScreensFound.value = 0;
        appState.liveElapsedSeconds.value = 0;
      }
      // Duration counts from here, the same start as the clock on screen.
      _activeSession = _activeSession!.startedNow();
      _startClock();
      _appendTimelineStep(
        action: 'Test session started',
        screenName: 'TestPilot',
        status: 'started',
      );
      unawaited(
        _runNativeLoop(
          sessionId: id,
          targetPackage: resolvedApp.packageName,
          objective: objective,
          maxSteps: depth.maxSteps,
        ),
      );
    } on NativeBridgeException catch (e) {
      await _eventSub?.cancel();
      isRunning.value = false;
      sessionStatus.value = 'Could not start';
      errorCode.value = e.code;
      // Plain words: platform messages can carry class names.
      errorMessage.value =
          const <String>[
            'accessibility_disabled',
            'service_not_connected',
          ].contains(e.code)
          ? 'Accessibility is off. Turn on TestPilot, then try again.'
          : 'Check that the app is still installed, then try again.';
      await _stopNativeAfterError(id);
      // It never started, so there is no run to save.
      await _persistSessionSnapshot('failed', save: false);
    } finally {
      _starting = false;
    }
  }

  Future<void> _runNativeLoop({
    required String sessionId,
    required String targetPackage,
    required String objective,
    required int maxSteps,
  }) async {
    final appState = Get.isRegistered<TestPilotStateService>()
        ? Get.find<TestPilotStateService>()
        : null;
    final stateAcct = appState?.testAccount.value;
    final resolvedUser = stateAcct?.emailOrUsername.trim() ?? '';
    final resolvedPass = stateAcct?.password ?? '';
    final tryTrickyInputs = appState?.tryTrickyInputs.value ?? true;

    final masker = _masker;
    final inputFactory = resolvedUser.isNotEmpty
        ? InputFactory(
            testEmail: resolvedUser,
            testPassword: resolvedPass.isEmpty ? null : resolvedPass,
            includeEdgeCases: tryTrickyInputs,
          )
        : InputFactory(includeEdgeCases: tryTrickyInputs);

    final neverTap = appState?.neverTapWords ?? const <String>[];
    final guard = SafetyGuard(
      blockedKeywords: <String>[
        ...SafetyGuard.defaultBlockedKeywords,
        ...neverTap
            .map((String w) => w.trim().toLowerCase())
            .where((String w) => w.isNotEmpty),
      ],
    );

    final loop = SessionLoop(nativeBridge: nativeBridge, safetyGuard: guard);
    _sessionLoop = loop;
    final storage = Get.isRegistered<StorageService>()
        ? Get.find<StorageService>()
        : null;
    final modelManager = Get.isRegistered<ModelManagerService>()
        ? Get.find<ModelManagerService>()
        : null;
    if (modelManager != null && !modelManager.hasStagedModel) {
      await modelManager.refreshStatus();
    }
    final localModelPath = modelManager?.stagedModelPath.value;
    final groqAdvisor = GroqAiProvider(
      storageService: storage,
      masker: () => masker,
    );
    final aiAdvisor = CompositeActionAdvisor(
      primary: OnDeviceAiProvider(
        modelManager: modelManager,
        nativeBridge: nativeBridge,
      ),
      cloud: groqAdvisor,
    );
    final preferCloud = Get.isRegistered<TestPilotStateService>() &&
        Get.find<TestPilotStateService>().preferCloudAi.value;
    final aiService = CompositeAiService(
      advisor: aiAdvisor,
      localModelPath: localModelPath,
      localBackendLabel: modelManager?.activeBackendLabel.value ?? 'LiteRT-LM',
      preferCloudFirst: preferCloud,
    );
    await aiService.load();
    final health = await aiService.healthCheck();
    aiObservations.add(
      'AI Runtime: ${health.backendLabel} (${health.modelName}, prompt ${health.promptVersion})',
    );
    // Wait up to 4s for the launched target app to render past its splash screen.
    for (var i = 0; i < 8; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!isRunning.value || loop.isStopped) return;
      try {
        final raw = await nativeBridge.getScreen();
        final pkg = raw['packageName']?.toString() ?? '';
        final nodes = raw['nodes'] as List<Object?>?;
        if (pkg == targetPackage && nodes != null && nodes.isNotEmpty) {
          break;
        }
      } on NativeBridgeException {
        break;
      }
    }
    try {
      await loop.run(
        sessionId: sessionId,
        targetPackage: targetPackage,
        objective: masker.mask(objective),
        aiAdvisor: aiAdvisor,
        aiService: aiService,
        inputFactory: inputFactory,
        masker: masker,
        maxSteps: maxSteps,
        callbacks: SessionLoopCallbacks(
          onScreenChanged: (String screenTitle) {
            currentScreen.value = screenTitle;
          },
          onStep: (TestStep raw) {
            // The loop counts from its own start; use the clock on screen.
            final step = _atClock(raw, elapsedSeconds.value);
            currentAction.value = step.action;
            completedSteps.value += 1;
            // 'warning' is a blocked action or an AI error: nothing was done.
            if (step.status != 'warning') realActions.value += 1;
            if (step.status == 'failed' || step.status == 'blocked') {
              failedTestCases.value += 1;
            } else {
              completedTestCases.value += 1;
            }
            timelineSteps.add(step);
          },
          onBug: (BugReport bug) {
            bugs.add(bug);
            discoveredBugs.value = bugs.length;
          },
          onA11yIssue: (String issue) {
            a11yIssues.add(issue);
          },
          onStatusChanged: (String status) {
            sessionStatus.value = status;
            // The loop paused itself; show Resume and stop the clock.
            if (status == otpStatus) isPaused.value = true;
          },
          onFinished: (String reason) => endReason.value = reason,
        ),
      );
      if (isRunning.value && !loop.isStopped) {
        await nativeBridge.stopTestSession(sessionId);
        if (isRecording.value) {
          try {
            final videoPath = await nativeBridge.stopRecording();
            if (videoPath != null && videoPath.isNotEmpty) {
              recordedVideoPath.value = videoPath;
              evidence.add(
                TestEvidence(
                  id: 'ev_vid_${DateTime.now().millisecondsSinceEpoch}',
                  sessionId: sessionId,
                  kind: 'video',
                  filePath: videoPath,
                  timestampSeconds: elapsedSeconds.value,
                  caption: 'Full session recording',
                ),
              );
              await _trimBugClips(sessionId: sessionId, fullVideoPath: videoPath);
            }
          } on NativeBridgeException catch (_) {}
          isRecording.value = false;
        }
        isRunning.value = false;
        _elapsedTimer?.cancel();
        if (sessionStatus.value == 'Running') {
          sessionStatus.value = 'Completed';
        }
        aiObservations.add(
          aiService.summarizeFindings(
            bugs: bugs.toList(),
            a11yIssues: a11yIssues.toList(),
            totalSteps: completedSteps.value,
          ),
        );
        if (aiService.metrics.totalCalls > 0) {
          aiObservations.add(
            'AI calls: ${aiService.metrics.totalCalls} (avg ${aiService.metrics.averageLatencyMs.round()} ms, fallbacks: ${aiService.metrics.fallbackCalls})',
          );
        }
        await aiService.dispose();
        await _persistSessionSnapshot(endReason.value ?? 'completed');
      }
    } catch (error) {
      final e = error is NativeBridgeException ? error : null;
      isRunning.value = false;
      _elapsedTimer?.cancel();
      sessionStatus.value = 'Error';
      errorCode.value = e?.code ?? 'unexpected';
      errorMessage.value = 'The test stopped because of an error.';
      await _stopNativeAfterError(sessionId);
      await _persistSessionSnapshot('failed');
    }
  }

  /// A test that broke must not leave the screen being recorded.
  Future<void> _stopNativeAfterError(String sessionId) async {
    try {
      await nativeBridge.stopTestSession(sessionId);
    } on NativeBridgeException catch (_) {}
    if (!isRecording.value) return;
    try {
      final videoPath = await nativeBridge.stopRecording();
      if (videoPath != null && videoPath.isNotEmpty) {
        recordedVideoPath.value = videoPath;
      }
    } on NativeBridgeException catch (_) {}
    isRecording.value = false;
  }

  /// Clearly labelled demo execution mode for UI verification without a phone.
  Future<void> startDemoSession({
    required ApkMetadata app,
    required String objective,
    required TestDepth depth,
    required List<TestCategory> categories,
    required List<TestScenario> scenarios,
  }) async {
    final id = 'demo_${DateTime.now().millisecondsSinceEpoch}';
    _resetState(id: id, appName: app.appName, demo: true);
    isRunning.value = true;
    isRecording.value = true;
    sessionStatus.value = 'Running (Demo)';
    _startClock();

    _activeSession = TestSession(
      id: id,
      app: app,
      objective: objective,
      depth: depth,
      categories: categories,
      environment: 'Demo Mode (Simulated Events)',
      status: 'running',
      startedAt: DateTime.now(),
      scenarios: scenarios,
      steps: const <TestStep>[],
      bugs: const <BugReport>[],
      evidence: const <TestEvidence>[],
      isDemoMode: true,
    );

    handleNativeEvent(
      NativeEvent(
        type: 'session_started',
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        sessionId: id,
        screenName: 'Launcher',
        action: 'Test session started',
      ),
    );
    handleNativeEvent(
      NativeEvent(
        type: 'foreground_app_changed',
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        sessionId: id,
        screenName: 'Login',
        packageName: app.packageName,
        action: 'Application launched',
      ),
    );
    handleNativeEvent(
      NativeEvent(
        type: 'crash_detected',
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        sessionId: id,
        screenName: 'Create account',
        action: 'Tapped Continue with 70-char name',
        message: '${app.appName} keeps stopping (SQLiteConstraintException)',
      ),
    );
    await _persistSessionSnapshot('completed');
    isRunning.value = false;
    isRecording.value = false;
    sessionStatus.value = 'Completed (Demo)';
    _elapsedTimer?.cancel();
  }

  Future<void> pauseTestSession() async {
    if (!isRunning.value || isPaused.value) return;
    isPaused.value = true;
    _sessionLoop?.pause();
    sessionStatus.value = 'Paused';
    _appendTimelineStep(
      action: 'Test session paused by tester',
      screenName: currentScreen.value,
      status: 'warning',
    );
  }

  Future<void> resumeTestSession() async {
    if (!isRunning.value || !isPaused.value) return;
    isPaused.value = false;
    _sessionLoop?.resume();
    sessionStatus.value = isDemoMode.value ? 'Running (Demo)' : 'Running';
    _appendTimelineStep(
      action: 'Test session resumed',
      screenName: currentScreen.value,
      status: 'started',
    );
  }

  Future<void> stopTestSession() async {
    _sessionLoop?.stop();
    _elapsedTimer?.cancel();
    if (!isDemoMode.value && sessionId.value.isNotEmpty) {
      if (isRecording.value) {
        try {
          final videoPath = await nativeBridge.stopRecording();
          if (videoPath != null && videoPath.isNotEmpty) {
            recordedVideoPath.value = videoPath;
            evidence.add(
              TestEvidence(
                id: 'ev_vid_${DateTime.now().millisecondsSinceEpoch}',
                sessionId: sessionId.value,
                kind: 'video',
                filePath: videoPath,
                timestampSeconds: elapsedSeconds.value,
                caption: 'Full session recording',
              ),
            );
            await _trimBugClips(
              sessionId: sessionId.value,
              fullVideoPath: videoPath,
            );
          }
        } on NativeBridgeException {
          // Recording may already have stopped.
        }
      }
      try {
        await nativeBridge.stopTestSession(sessionId.value);
      } on NativeBridgeException {
        // Native handler may not be registered in Phase 0/host environment.
      }
    }
    await _eventSub?.cancel();
    isRunning.value = false;
    isPaused.value = false;
    isRecording.value = false;
    sessionStatus.value = 'Stopped';
    _appendTimelineStep(
      action: 'Test session stopped',
      screenName: currentScreen.value,
      status: 'passed',
    );
    await _persistSessionSnapshot('stopped');
  }

  /// Processes an incoming [NativeEvent] from `EventChannel("testpilot/events")`.
  void handleNativeEvent(NativeEvent event) {
    if (event.screenName.isNotEmpty) {
      currentScreen.value = event.screenName;
    }

    switch (event.type) {
      case 'session_started':
        sessionStatus.value = isDemoMode.value ? 'Running (Demo)' : 'Running';
        _appendTimelineStep(
          action: event.action.isNotEmpty ? event.action : 'Test session started',
          screenName: event.screenName,
          status: 'started',
        );
      case 'screen_changed':
      case 'foreground_app_changed':
        _appendTimelineStep(
          action: event.action.isNotEmpty
              ? event.action
              : '${event.screenName} screen detected',
          screenName: event.screenName,
          status: 'passed',
          screenshotPath: event.screenshotPath,
        );
      case 'action_result':
        final ok = event.payload['success'] != false;
        realActions.value += 1;
        if (ok) {
          completedTestCases.value += 1;
        } else {
          failedTestCases.value += 1;
        }
        _appendTimelineStep(
          action: event.action,
          screenName: event.screenName,
          status: ok ? 'passed' : 'failed',
          detail: event.message,
          screenshotPath: event.screenshotPath,
        );
      case 'session_stop_requested':
        unawaited(stopTestSession());
      case 'flutter_error':
        _appendTimelineStep(
          action: event.message.isNotEmpty ? event.message : 'Flutter error logged',
          screenName: event.screenName,
          status: 'warning',
        );
      case 'crash_detected':
      case 'anr_detected':
        failedTestCases.value += 1;
        final isCrash = event.type == 'crash_detected';
        final bug = BugReport(
          id: 'bug_${sessionId.value}_${bugs.length + 1}',
          title: isCrash
              ? 'App crash on ${event.screenName}'
              : 'ANR freeze on ${event.screenName}',
          description: event.message.isNotEmpty
              ? event.message
              : 'Unexpected runtime failure detected by Android backend.',
          severity: isCrash ? 'Critical' : 'High',
          screenName: event.screenName.isNotEmpty ? event.screenName : 'Unknown',
          reproductionSteps: timelineSteps
              .map((TestStep s) => s.action)
              .toList(),
          expectedResult: 'Application remains responsive without crashing.',
          actualResult: event.message,
          screenshotPath: event.screenshotPath,
          videoTimestamp: elapsedSeconds.value.toDouble(),
          confidence: 0.95,
          verificationStatus: VerificationStatus.confirmedFailure.label,
        );
        bugs.add(bug);
        discoveredBugs.value = bugs.length;
        _appendTimelineStep(
          action: event.action.isNotEmpty
              ? event.action
              : 'Unexpected response detected',
          screenName: event.screenName,
          status: 'failed',
          detail: event.message,
          screenshotPath: event.screenshotPath,
        );
        if (event.screenshotPath != null) {
          evidence.add(
            TestEvidence(
              id: 'ev_${sessionId.value}_${evidence.length + 1}',
              sessionId: sessionId.value,
              bugId: bug.id,
              kind: 'screenshot',
              filePath: event.screenshotPath!,
              timestampSeconds: elapsedSeconds.value,
              caption: bug.title,
            ),
          );
        }
      case 'recording_status':
        isRecording.value = event.payload['recording'] == true;
      case 'session_completed':
        isRunning.value = false;
        isRecording.value = false;
        sessionStatus.value = 'Completed';
        _elapsedTimer?.cancel();
        _persistSessionSnapshot('completed');
    }
  }

  void _listenToNativeEvents() {
    _eventSub?.cancel();
    _eventSub = nativeBridge.nativeEvents.listen(
      handleNativeEvent,
      onError: (Object error) {
        errorMessage.value = 'The test stopped because of an error.';
      },
    );
  }

  void _startClock() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isRunning.value && !isPaused.value) {
        elapsedSeconds.value += 1;
      }
    });
  }

  TestStep _atClock(TestStep s, int seconds, {String? id, int? number}) =>
      TestStep(
        id: id ?? s.id,
        sessionId: s.sessionId,
        stepNumber: number ?? s.stepNumber,
        action: s.action,
        screenName: s.screenName,
        status: s.status,
        timestampSeconds: seconds,
        detail: s.detail,
        screenshotPath: s.screenshotPath,
      );

  void _resetState({
    required String id,
    required String appName,
    required bool demo,
  }) {
    sessionId.value = id;
    targetAppName.value = appName;
    isDemoMode.value = demo;
    isPaused.value = false;
    isRecording.value = false;
    currentScreen.value = '—';
    currentAction.value = '';
    completedSteps.value = 0;
    realActions.value = 0;
    completedTestCases.value = 0;
    failedTestCases.value = 0;
    discoveredBugs.value = 0;
    elapsedSeconds.value = 0;
    errorMessage.value = null;
    errorCode.value = null;
    endReason.value = null;
    recordedVideoPath.value = null;
    timelineSteps.clear();
    bugs.clear();
    evidence.clear();
    a11yIssues.clear();
    aiObservations.clear();
  }

  void _appendTimelineStep({
    required String action,
    required String screenName,
    required String status,
    String detail = '',
    String? screenshotPath,
  }) {
    completedSteps.value += 1;
    currentAction.value = action;
    timelineSteps.add(
      TestStep(
        id: 'step_${completedSteps.value}',
        sessionId: sessionId.value,
        stepNumber: completedSteps.value,
        action: action,
        screenName: screenName,
        status: status,
        timestampSeconds: elapsedSeconds.value,
        detail: detail,
        screenshotPath: screenshotPath,
      ),
    );
    if (Get.isRegistered<TestPilotStateService>()) {
      final appState = Get.find<TestPilotStateService>();
      appState.liveStep.value = completedSteps.value;
      appState.liveElapsedSeconds.value = elapsedSeconds.value;
      appState.liveScreensFound.value = timelineSteps
          .map((TestStep s) => s.screenName.trim())
          .where((String s) => s.isNotEmpty && s != '—' && s != 'TestPilot')
          .toSet()
          .length;
    }
  }

  Future<void> _persistSessionSnapshot(String status, {bool save = true}) async {
    final base = _activeSession;
    if (base == null) return;
    // Nothing done and nothing found: never call that a finished test.
    final finalStatus = realActions.value == 0 && bugs.isEmpty
        ? 'not_run'
        : status;
    _activeSession = TestSession(
      id: base.id,
      app: base.app,
      objective: _masker.mask(base.objective),
      depth: base.depth,
      categories: base.categories,
      additionalInstructions: _masker.mask(base.additionalInstructions),
      environment: base.environment,
      status: finalStatus,
      startedAt: base.startedAt,
      // ponytail: end = start + clock, so pauses are not counted anywhere.
      endedAt: base.startedAt.add(Duration(seconds: elapsedSeconds.value)),
      scenarios: base.scenarios,
      // Native events reach the timeline without passing through the loop.
      // Loop and log lines were numbered separately: number them once, in order.
      // The session id keeps each row's key apart from other sessions.
      steps: <TestStep>[
        for (final (int i, TestStep s) in timelineSteps.indexed)
          _masker.step(
            _atClock(
              s,
              s.timestampSeconds,
              id: '${base.id}_${i + 1}',
              number: i + 1,
            ),
          ),
      ],
      bugs: bugs.map(_masker.bug).toList(),
      evidence: evidence.toList(),
      a11yIssues: _masker.maskAll(a11yIssues),
      aiObservations: _masker.maskAll(aiObservations),
      isDemoMode: base.isDemoMode,
    );
    // Demo results are made up: never save them or show them as a run.
    if (base.isDemoMode || !save) return;
    try {
      await database.saveSession(_activeSession!);
    } catch (_) {
      // Ignore DB persistence errors if running in unmocked unit tests.
    }
    if (Get.isRegistered<TestPilotStateService>()) {
      final appState = Get.find<TestPilotStateService>();
      if (finalStatus != 'running') {
        appState.hasActiveTest.value = false;
      }
      appState.upsertRunFromSession(
        _activeSession!,
        blockedMessage: errorMessage.value,
      );
    }
  }

  Future<void> _trimBugClips({
    required String sessionId,
    required String fullVideoPath,
  }) async {
    final baseDir = fullVideoPath.replaceAll(RegExp(r'[/\\][^/\\]+$'), '');
    for (final bug in bugs.take(5)) {
      final ts = bug.videoTimestamp;
      if (ts == null) continue;
      final startMs = ((ts - 10.0) * 1000).round().clamp(0, 86_400_000);
      final endMs = ((ts + 3.0) * 1000).round().clamp(startMs + 2000, 86_400_000);
      final outPath = '$baseDir/clip_${bug.id}.mp4';
      try {
        final trimmed = await nativeBridge.trimClip(
          videoPath: fullVideoPath,
          startMs: startMs,
          endMs: endMs,
          outputPath: outPath,
        );
        if (trimmed != null && trimmed.isNotEmpty) {
          evidence.add(
            TestEvidence(
              id: 'ev_clip_${bug.id}',
              sessionId: sessionId,
              bugId: bug.id,
              kind: 'video',
              filePath: trimmed,
              timestampSeconds: ts.round(),
              caption: 'Bug clip [t-10s..t+3s] for ${bug.title}',
            ),
          );
        }
      } on NativeBridgeException {
        // Keep full recording fallback if clip trimming fails.
      }
    }
  }
}

extension on TestSession {
  /// The session with its start moved to now; nothing is recorded yet.
  TestSession startedNow() => TestSession(
    id: id,
    app: app,
    objective: objective,
    depth: depth,
    categories: categories,
    additionalInstructions: additionalInstructions,
    environment: environment,
    status: status,
    startedAt: DateTime.now(),
    scenarios: scenarios,
    steps: steps,
    bugs: bugs,
    evidence: evidence,
    isDemoMode: isDemoMode,
  );
}
