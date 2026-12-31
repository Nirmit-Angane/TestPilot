import 'dart:async';

import '../core/models/qa_models.dart';
import '../core/services/native_bridge_service.dart';
import '../features/ai_planner/services/groq_ai_provider.dart';
import '../features/ai_planner/validators/safety_guard.dart';
import 'actions/action_runner.dart';
import 'ai/ai_service.dart';
import 'explorer/explorer.dart';
import 'explorer/input_factory.dart';
import 'oracles/oracles.dart';
import 'perception/perception.dart';
import 'perception/screen_model.dart';
import 'safety/credential_masker.dart';

/// Why a test ended by itself. Saved as the session status.
const String endNothingNew = 'Finished: nothing new to test';
const String endStepLimit = 'Stopped at the step limit';

/// Callbacks emitted by [SessionLoop] as each real step executes.
class SessionLoopCallbacks {
  const SessionLoopCallbacks({
    this.onStep,
    this.onBug,
    this.onA11yIssue,
    this.onScreenChanged,
    this.onStatusChanged,
    this.onFinished,
  });

  final void Function(TestStep step)? onStep;
  final void Function(BugReport bug)? onBug;
  final void Function(String issue)? onA11yIssue;
  final void Function(String screenTitle)? onScreenChanged;
  final void Function(String status)? onStatusChanged;

  /// [endNothingNew] or [endStepLimit]. Not called when the user stops.
  final void Function(String reason)? onFinished;
}

const String _ownPackage = 'com.smoothoperator.testpilot';

/// Pure-Dart autonomous testing loop:
/// Perceive -> Locate -> Check Oracles -> Decide -> SafetyGuard -> Act -> Settle -> Log.
class SessionLoop {
  SessionLoop({
    required this.nativeBridge,
    SafetyGuard? safetyGuard,
    RuleBasedExplorer? explorer,
    OracleRunner? oracleRunner,
    ActionRunner? actionRunner,
    this.stepDelay = const Duration(milliseconds: 250),
    this.blankRecheckDelay = const Duration(seconds: 2),
  }) : safetyGuard = safetyGuard ?? SafetyGuard(),
       explorer = explorer ?? const RuleBasedExplorer(),
       oracleRunner = oracleRunner ?? OracleRunner(),
       actionRunner = actionRunner ?? ActionRunner(nativeBridge);

  final NativeBridgeService nativeBridge;
  final SafetyGuard safetyGuard;
  final RuleBasedExplorer explorer;
  final OracleRunner oracleRunner;
  final ActionRunner actionRunner;
  final Duration stepDelay;
  final Duration blankRecheckDelay;

  final ScreenGraph graph = ScreenGraph();
  final Set<String> _reportedFingerprints = <String>{};
  final Set<String> _reportedA11yKeys = <String>{};
  final Set<String> _typedInputs = <String>{};

  bool _paused = false;
  bool _stopped = false;

  bool get isPaused => _paused;
  bool get isStopped => _stopped;

  void pause() => _paused = true;
  void resume() => _paused = false;
  void stop() => _stopped = true;

  Future<void> run({
    required String sessionId,
    required String targetPackage,
    required int maxSteps,
    String objective = '',
    AiActionAdvisor? aiAdvisor,
    AiService? aiService,
    InputFactory? inputFactory,
    CredentialMasker masker = const CredentialMasker(),
    SessionLoopCallbacks callbacks = const SessionLoopCallbacks(),
  }) async {
    // _stopped is not reset: a Stop pressed before run() must hold.
    _paused = false;
    // Everything that leaves the loop is masked here, in one place.
    final out = callbacks;
    callbacks = SessionLoopCallbacks(
      onStep: (TestStep s) => out.onStep?.call(masker.step(s)),
      onBug: (BugReport b) => out.onBug?.call(masker.bug(b)),
      onA11yIssue: (String i) => out.onA11yIssue?.call(masker.mask(i)),
      onScreenChanged: (String t) => out.onScreenChanged?.call(masker.mask(t)),
      onStatusChanged: out.onStatusChanged,
      onFinished: out.onFinished,
    );
    _reportedFingerprints.clear();
    _reportedA11yKeys.clear();
    _typedInputs.clear();

    final effectiveExplorer = inputFactory != null
        ? RuleBasedExplorer(inputFactory: inputFactory)
        : explorer;

    final sessionStartMs = DateTime.now().millisecondsSinceEpoch;
    ScreenSnapshot? previousScreen;
    ProposedAction? previousAction;
    ActionResult? previousResult;
    final recentStepDescriptions = <String>[];
    var backInRow = 0;
    int? untappedAtRestart;
    var failedLaunches = 0;
    var ranOutOfThings = false;

    for (var stepIndex = 1; stepIndex <= maxSteps; stepIndex++) {
      if (_stopped) {
        callbacks.onStatusChanged?.call('Stopped');
        break;
      }

      while (_paused && !_stopped) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      if (_stopped) {
        callbacks.onStatusChanged?.call('Stopped');
        break;
      }

      // 1. Perceive
      var screen = PerceptionEngine.fromRawSnapshot(
        await nativeBridge.getScreen(),
      );
      // A blank screen only counts if it stays blank. A crashed app leaves an
      // empty window under its own name for a few seconds; wait for it to go,
      // so that is reported as a crash and not as a blank screen.
      for (var i = 0;
          i < 5 &&
              screen.traits.isBlank &&
              (screen.packageName == targetPackage ||
                  screen.packageName.isEmpty) &&
              previousAction != null &&
              previousAction.actionType != ExplorerActionType.global;
          i++) {
        await Future<void>.delayed(blankRecheckDelay);
        screen = PerceptionEngine.fromRawSnapshot(
          await nativeBridge.getScreen(),
        );
      }
      callbacks.onScreenChanged?.call(screen.title);

      // If we left the target app (e.g., crash dropped to Launcher or opened another app)
      // and it's not a system permission/crash dialog, report before relaunching.
      if (targetPackage.isNotEmpty &&
          screen.packageName.isNotEmpty &&
          screen.packageName != targetPackage &&
          !screen.traits.hasDialog) {
        final weCausedIt =
            previousAction?.actionType == ExplorerActionType.global;
        final wasInTarget = previousScreen?.packageName == targetPackage;
        final launcherLike = RegExp(
          r'launcher|home|systemui',
          caseSensitive: false,
        ).hasMatch(screen.packageName);
        // Android shows the app behind a crashed one, which is usually us.
        // ponytail: opening TestPilot by hand mid-run looks the same as a crash.
        final backToUs = screen.packageName == _ownPackage;
        final closed = launcherLike || backToUs;

        if (wasInTarget && !weCausedIt) {
          if (previousAction?.element != null) {
            graph.markTried(
              screenSignature: previousScreen!.signature,
              elementKey: previousAction!.element!.key,
              outcome: 'left_app:${screen.packageName}',
              leavesApp: true,
            );
          }
          final fp =
              'exit:${previousScreen!.title}:${previousAction?.description ?? ''}';
          if (_reportedFingerprints.add(fp)) {
            final elapsedSec = ((DateTime.now().millisecondsSinceEpoch -
                        sessionStartMs) /
                    1000.0)
                .clamp(0.0, 86400.0);
            final shot = backToUs ? null : await _tryCaptureScreenshot();
            callbacks.onBug?.call(
              BugReport(
                id: 'bug_${DateTime.now().millisecondsSinceEpoch}_exit',
                title: closed
                    ? 'App closed unexpectedly on ${previousScreen.title}'
                    : 'App left unexpectedly to ${screen.packageName}',
                description: masker.mask(
                  'After "${previousAction?.description ?? 'an action'}" the target app was no longer in the foreground.',
                ),
                severity: closed ? 'Critical' : 'Medium',
                screenName: previousScreen.title,
                reproductionSteps: masker.maskAll(recentStepDescriptions),
                expectedResult: 'App stays open and completes the action.',
                actualResult: closed
                    ? 'The app closed.'
                    : 'Foreground app changed to ${screen.packageName}.',
                screenshotPath: shot,
                videoTimestamp: elapsedSec,
                confidence: closed ? 0.9 : 0.6,
                verificationStatus: (closed
                        ? VerificationStatus.confirmedFailure
                        : VerificationStatus.suspectedIssue)
                    .label,
              ),
            );
          }
        }
        if (weCausedIt && wasInTarget) {
          graph.nodeFor(previousScreen!.signature)?.backLeavesApp = true;
        }
        // ponytail: three launches that never come up end the run.
        failedLaunches =
            await _launchAndWait(targetPackage) ? 0 : failedLaunches + 1;
        if (failedLaunches >= 3) {
          callbacks.onStatusChanged?.call('Stopped');
          break;
        }
        backInRow = 0;
        previousScreen = null;
        // The next screen is an app start, not the result of an action.
        previousAction = null;
        previousResult = null;
        continue;
      }

      // 2. Locate in ScreenGraph
      final isNewScreen = !graph.nodes.containsKey(screen.signature);
      graph.findOrAdd(screen, step: stepIndex);
      String? stepScreenshotPath;
      if (isNewScreen) {
        stepScreenshotPath = await _tryCaptureScreenshot();
      }
      if (previousScreen != null && previousAction?.element != null) {
        graph.recordEdge(
          ScreenEdge(
            fromSignature: previousScreen.signature,
            elementKey: previousAction!.element!.key,
            toSignature: screen.signature,
            step: stepIndex,
          ),
        );
      }

      // 3. Run Oracles & A11y audit
      final elapsedSec =
          ((DateTime.now().millisecondsSinceEpoch - sessionStartMs) / 1000.0)
              .clamp(0.0, 86400.0);
      final findings = oracleRunner.evaluate(
        before: previousScreen,
        after: screen,
        lastAction: previousAction,
        lastResult: previousResult,
        targetPackage: targetPackage,
        recentSteps: masker.maskAll(recentStepDescriptions),
        reportedFingerprints: _reportedFingerprints,
        typedInputs: _typedInputs,
        videoTimestampSeconds: elapsedSec,
      );
      for (final bug in findings) {
        stepScreenshotPath ??= await _tryCaptureScreenshot();
        callbacks.onBug?.call(
          BugReport(
            id: bug.id,
            title: masker.mask(bug.title),
            description: masker.mask(bug.description),
            severity: bug.severity,
            screenName: bug.screenName,
            reproductionSteps: masker.maskAll(bug.reproductionSteps),
            expectedResult: bug.expectedResult,
            actualResult: masker.mask(bug.actualResult),
            screenshotPath: stepScreenshotPath ?? bug.screenshotPath,
            videoTimestamp: bug.videoTimestamp,
            confidence: bug.confidence,
            verificationStatus: bug.verificationStatus,
          ),
        );
      }

      final a11yFindings = A11yOracle.audit(
        screen,
        targetPackage: targetPackage,
        reportedA11yKeys: _reportedA11yKeys,
      );
      for (final issue in a11yFindings) {
        callbacks.onA11yIssue?.call(issue);
      }

      // 4. Decide next action (rules first; AI vision/text advisor when rules have nothing)
      var proposed = effectiveExplorer.decideNext(
        screen: screen,
        graph: graph,
        targetPackage: targetPackage,
        backCountInRow: backInRow,
      );

      final hasNoInteractiveNodes =
          screen.elements.where((ElementRef e) => e.isInteractive).isEmpty;
      if ((aiService != null || aiAdvisor != null) &&
          (proposed.actionType == ExplorerActionType.done ||
              hasNoInteractiveNodes)) {
        stepScreenshotPath ??= await _tryCaptureScreenshot();
        final aiProposed = aiService != null
            ? await aiService.chooseNextAction(
                objective: objective,
                screen: screen,
                recentSteps: recentStepDescriptions,
                screenshotPath: stepScreenshotPath,
                masker: masker,
              )
            : await aiAdvisor!.proposeNextAction(
                objective: objective,
                screen: screen,
                recentSteps: recentStepDescriptions,
                screenshotPath: stepScreenshotPath,
              );
        if (aiProposed != null) {
          proposed = aiProposed;
        } else if (aiAdvisor is GroqAiProvider &&
            aiAdvisor.lastError != null) {
          callbacks.onStep?.call(
            TestStep(
              id: 'step_${sessionId}_${stepIndex}_ai_err',
              sessionId: sessionId,
              stepNumber: stepIndex,
              timestampSeconds:
                  ((DateTime.now().millisecondsSinceEpoch - sessionStartMs) ~/
                          1000)
                      .clamp(0, 86400),
              screenName: screen.title,
              action: 'AI advisor error',
              status: 'warning',
              detail: aiAdvisor.lastError!,
            ),
          );
        } else if (stepIndex <= 2 && stepScreenshotPath != null) {
          // App may still be on its splash screen; wait and retry before giving up.
          await Future<void>.delayed(const Duration(milliseconds: 1500));
          continue;
        }
      }

      if (proposed.actionType == ExplorerActionType.done) {
        // Some buttons can only be reached from a fresh start (a login screen
        // that the app replaced). Restart while that still finds new taps.
        // ponytail: no path replay, so only screens the rules walk to again.
        final untapped = graph.untappedButtons(targetPackage);
        if (untapped > 0 &&
            (untappedAtRestart == null || untapped < untappedAtRestart)) {
          untappedAtRestart = untapped;
          await _launchAndWait(targetPackage, fresh: true);
          previousScreen = null;
          previousAction = null;
          previousResult = null;
          backInRow = 0;
          const restart = 'Restart the app';
          recentStepDescriptions
            ..clear()
            ..add(restart);
          callbacks.onStep?.call(
            TestStep(
              id: 'step_${sessionId}_$stepIndex',
              sessionId: sessionId,
              stepNumber: stepIndex,
              timestampSeconds:
                  ((DateTime.now().millisecondsSinceEpoch - sessionStartMs) ~/
                          1000)
                      .clamp(0, 86400),
              screenName: screen.title,
              action: restart,
              status: 'passed',
              detail: 'To try buttons that were not tapped yet.',
            ),
          );
          continue;
        }
        callbacks.onStatusChanged?.call('Completed');
        ranOutOfThings = true;
        break;
      }

      if (proposed.actionType == ExplorerActionType.wait && screen.traits.isOtp) {
        callbacks.onStatusChanged?.call('Paused (OTP required)');
        _paused = true;
        await Future<void>.delayed(const Duration(milliseconds: 400));
        previousScreen = screen;
        continue;
      }

      // 5. SafetyGuard check (cannot be bypassed; checks label, description, and resId)
      // A tap or type by x/y is judged by the element under that point.
      final isBlind =
          proposed.element == null &&
          (proposed.actionType == ExplorerActionType.tap ||
              proposed.actionType == ExplorerActionType.type);
      final underPoint =
          isBlind && proposed.tapX != null && proposed.tapY != null
          ? screen.textUnderPoint(proposed.tapX!, proposed.tapY!)
          : null;
      final safetyText = <String>[
        proposed.description,
        if (proposed.element?.contentDesc != null)
          proposed.element!.contentDesc!,
        if (proposed.element?.resId != null) proposed.element!.resId!,
        ?underPoint,
        if (proposed.actionType == ExplorerActionType.tap &&
            proposed.element != null)
          screen.textInside(proposed.element!),
      ].join(' ');
      final safety = isBlind && underPoint == null
          ? const SafetyCheckResult(
              allowed: false,
              reason: 'No element under that point, so it cannot be checked.',
            )
          : safetyGuard.evaluateAction(safetyText);
      if (!safety.allowed) {
        if (proposed.element != null) {
          graph.markTried(
            screenSignature: screen.signature,
            elementKey: proposed.element!.key,
            dangerous: true,
            outcome: safety.reason,
          );
        }
        callbacks.onStep?.call(
          TestStep(
            id: 'step_${sessionId}_$stepIndex',
            sessionId: sessionId,
            stepNumber: stepIndex,
            timestampSeconds:
                ((DateTime.now().millisecondsSinceEpoch - sessionStartMs) ~/ 1000)
                    .clamp(0, 86400),
            screenName: screen.title,
            action: 'Blocked: ${proposed.description}',
            status: 'warning',
            detail: safety.reason ?? '',
          ),
        );
        previousScreen = screen;
        previousAction = null;
        previousResult = null;
        continue;
      }

      // Stop may have been pressed while the AI was thinking.
      if (_stopped) {
        callbacks.onStatusChanged?.call('Stopped');
        break;
      }

      // 6. Execute action + Settle
      if (proposed.actionType == ExplorerActionType.type &&
          proposed.text != null &&
          proposed.text!.isNotEmpty) {
        _typedInputs.add(proposed.text!);
      }
      final result = await actionRunner.execute(proposed);
      if (proposed.actionType == ExplorerActionType.global) {
        backInRow += 1;
      } else {
        backInRow = 0;
      }

      if (proposed.element != null) {
        graph.markTried(
          screenSignature: screen.signature,
          elementKey: proposed.element!.key,
          outcome: result.ok ? 'ok' : result.error,
          leavesApp:
              targetPackage.isNotEmpty &&
              screen.packageName.isNotEmpty &&
              screen.packageName != targetPackage,
        );
      }

      // 7. Log step (masked)
      final safeAction = masker.mask(proposed.description);
      recentStepDescriptions.add(safeAction);
      if (recentStepDescriptions.length > 8) {
        recentStepDescriptions.removeAt(0);
      }

      callbacks.onStep?.call(
        TestStep(
          id: 'step_${sessionId}_$stepIndex',
          sessionId: sessionId,
          stepNumber: stepIndex,
          timestampSeconds:
              ((DateTime.now().millisecondsSinceEpoch - sessionStartMs) ~/ 1000)
                  .clamp(0, 86400),
          screenName: screen.title,
          action: safeAction,
          status: result.ok ? 'passed' : 'failed',
          detail: masker.mask(result.error ?? proposed.reason),
          screenshotPath: stepScreenshotPath,
        ),
      );

      previousScreen = screen;
      previousAction = proposed;
      previousResult = result;

      if (stepDelay > Duration.zero) {
        await Future<void>.delayed(stepDelay);
      }
    }
    if (!_stopped) {
      callbacks.onFinished?.call(ranOutOfThings ? endNothingNew : endStepLimit);
    }
  }

  /// Opens the app, then waits until it has drawn something. Acting on a slow
  /// app before it has a window (Back, above all) makes Android report an ANR.
  /// Gives up after about 20 seconds, so a truly blank app is still tested.
  /// False if the app never showed up.
  Future<bool> _launchAndWait(String targetPackage, {bool fresh = false}) async {
    await nativeBridge.launchApp(targetPackage, fresh: fresh);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    for (var i = 0; i < 38; i++) {
      if (_stopped) return true;
      final raw = await nativeBridge.getScreen();
      final nodes = raw['nodes'] as List<Object?>? ?? const <Object?>[];
      if (raw['packageName'] == targetPackage && nodes.isNotEmpty) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return false;
  }

  Future<String?> _tryCaptureScreenshot() async {
    try {
      return await nativeBridge.captureScreenshot();
    } on NativeBridgeException {
      return null;
    }
  }
}
