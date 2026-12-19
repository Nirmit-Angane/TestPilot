import '../../core/models/qa_models.dart';
import '../../core/services/native_bridge_service.dart';
import '../explorer/explorer.dart';

/// Executes approved [ProposedAction]s over [NativeBridgeService] and waits
/// for the Android UI hierarchy to settle.
class ActionRunner {
  const ActionRunner(this.nativeBridge);

  final NativeBridgeService nativeBridge;

  Future<ActionResult> execute(
    ProposedAction action, {
    int settleTimeoutMs = 2500,
  }) async {
    final sw = Stopwatch()..start();

    switch (action.actionType) {
      case ExplorerActionType.tap:
      case ExplorerActionType.type:
      case ExplorerActionType.scroll:
        final result = await nativeBridge.performAction(action.toActionPayload());
        if (result.ok) {
          await nativeBridge.waitForIdle(timeoutMs: settleTimeoutMs);
        }
        return result;

      case ExplorerActionType.global:
        final code = action.globalActionCode ?? RuleBasedExplorer.globalActionBack;
        final ok = await nativeBridge.globalAction(code);
        if (ok) {
          await nativeBridge.waitForIdle(timeoutMs: settleTimeoutMs);
        }
        sw.stop();
        return ActionResult(
          ok: ok,
          durationMs: sw.elapsedMilliseconds,
          error: ok ? null : 'globalAction($code) returned false',
        );

      case ExplorerActionType.wait:
        await nativeBridge.waitForIdle(timeoutMs: settleTimeoutMs);
        sw.stop();
        return ActionResult(ok: true, durationMs: sw.elapsedMilliseconds);

      case ExplorerActionType.done:
        sw.stop();
        return ActionResult(ok: true, durationMs: sw.elapsedMilliseconds);
    }
  }
}
