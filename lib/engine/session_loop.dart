import 'dart:async';

import '../core/models/qa_models.dart';
import '../core/services/native_bridge_service.dart';
import '../features/ai_planner/validators/safety_guard.dart';
import 'actions/action_runner.dart';
import 'explorer/explorer.dart';
import 'explorer/input_factory.dart';
import 'oracles/oracles.dart';
import 'perception/perception.dart';
import 'perception/screen_model.dart';

/// Callbacks emitted by [SessionLoop] as each real step executes.
class SessionLoopCallbacks {
  const SessionLoopCallbacks({
    this.onStep,
    this.onBug,
    this.onScreenChanged,
    this.onStatusChanged,
  });

  final void Function(TestStep step)? onStep;
  final void Function(BugReport bug)? onBug;
  final void Function(String screenTitle)? onScreenChanged;
  final void Function(String status)? onStatusChanged;
}

/// Pure-Dart autonomous testing loop:
/// Perceive -> Locate -> Check Oracles -> Decide -> SafetyGuard -> Act -> Settle -> Log.
class SessionLoop {
  SessionLoop({
    required this.nativeBridge,
    this.safetyGuard = const SafetyGuard(),
    RuleBasedExplorer? explorer,
    OracleRunner? oracleRunner,
    ActionRunner? actionRunner,
    this.stepDelay = const Duration(milliseconds: 250),
  }) : explorer = explorer ?? const RuleBasedExplorer(),
       oracleRunner = oracleRunner ?? OracleRunner(),
       actionRunner = actionRunner ?? ActionRunner(nativeBridge);

  final NativeBridgeService nativeBridge;
  final SafetyGuard safetyGuard;
  final RuleBasedExplorer explorer;
  final OracleRunner oracleRunner;
  final ActionRunner actionRunner;
  final Duration stepDelay;

  final ScreenGraph graph = ScreenGraph();
  final Set<String> _reportedFingerprints = <String>{};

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
    InputFactory? inputFactory,
    SessionLoopCallbacks callbacks = const SessionLoopCallbacks(),
  }) async {
    _paused = false;
    _stopped = false;
    _reportedFingerprints.clear();

    final effectiveExplorer = inputFactory != null
        ? RuleBasedExplorer(inputFactory: inputFactory)
        : explorer;

    final sessionStartMs = DateTime.now().millisecondsSinceEpoch;
    ScreenSnapshot? previousScreen;
    ProposedAction? previousAction;
    ActionResult? previousResult;
    final recentStepDescriptions = <String>[];
    var backInRow = 0;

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
      final rawScreen = await nativeBridge.getScreen();
      final screen = PerceptionEngine.fromRawSnapshot(rawScreen);
      callbacks.onScreenChanged?.call(screen.title);

      // If we are on the launcher/Recents (not target app and not a system dialog),
      // re-bring targetPackage to foreground once instead of tapping launcher icons.
      if (targetPackage.isNotEmpty &&
          screen.packageName.isNotEmpty &&
          screen.packageName != targetPackage &&
          !screen.traits.hasDialog &&
          backInRow >= 1) {
        await nativeBridge.launchApp(targetPackage);
        await Future<void>.delayed(const Duration(milliseconds: 800));
        backInRow = 0;
        continue;
      }

      // 2. Locate in ScreenGraph
      graph.findOrAdd(screen, step: stepIndex);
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

      // 3. Run Oracles
      final findings = oracleRunner.evaluate(
        before: previousScreen,
        after: screen,
        lastAction: previousAction,
        lastResult: previousResult,
        targetPackage: targetPackage,
        recentSteps: recentStepDescriptions,
        reportedFingerprints: _reportedFingerprints,
      );
      for (final bug in findings) {
        callbacks.onBug?.call(bug);
      }

      // 4. Decide next action
      final proposed = effectiveExplorer.decideNext(
        screen: screen,
        graph: graph,
        targetPackage: targetPackage,
        backCountInRow: backInRow,
      );

      if (proposed.actionType == ExplorerActionType.done) {
        callbacks.onStatusChanged?.call('Completed');
        break;
      }

      if (proposed.actionType == ExplorerActionType.wait && screen.traits.isOtp) {
        callbacks.onStatusChanged?.call('Paused (OTP required)');
        _paused = true;
        await Future<void>.delayed(const Duration(milliseconds: 400));
        previousScreen = screen;
        continue;
      }

      // 5. SafetyGuard check (cannot be bypassed)
      final safety = safetyGuard.evaluateAction(proposed.description);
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
        continue;
      }

      // 6. Execute action + Settle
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

      // 7. Log step
      recentStepDescriptions.add(proposed.description);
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
          action: proposed.description,
          status: result.ok ? 'passed' : 'failed',
          detail: result.error ?? proposed.reason,
        ),
      );

      previousScreen = screen;
      previousAction = proposed;
      previousResult = result;

      if (stepDelay > Duration.zero) {
        await Future<void>.delayed(stepDelay);
      }
    }
  }
}
