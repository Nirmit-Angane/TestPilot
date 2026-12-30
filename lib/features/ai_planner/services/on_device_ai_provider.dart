import 'dart:async';

import 'package:get/get.dart';

import '../../../core/services/native_bridge_service.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../engine/explorer/explorer.dart';
import '../../../engine/perception/screen_model.dart';
import '../../ai_setup/services/model_manager_service.dart';
import 'ai_provider.dart';
import 'groq_ai_provider.dart';

/// On-device Gemma 4 E2B provider backed by Android `LocalLlmManager` (LiteRT-LM).
///
/// Enforces bounded latency ([planTimeout] / [stepTimeout]) so a slow or
/// silent model cannot hang a test.
class OnDeviceAiProvider implements AIProvider, AiActionAdvisor {
  OnDeviceAiProvider({
    ModelManagerService? modelManager,
    NativeBridgeService? nativeBridge,
    this.planTimeout = const Duration(seconds: 12),
    this.stepTimeout = const Duration(seconds: 6),
  })  : _modelManagerOverride = modelManager,
        _nativeBridgeOverride = nativeBridge;

  final ModelManagerService? _modelManagerOverride;
  final NativeBridgeService? _nativeBridgeOverride;
  final Duration planTimeout;
  final Duration stepTimeout;

  String? lastError;
  bool lastCallTimedOutOrLostComm = false;
  int lastLatencyMs = 0;

  ModelManagerService? get _modelManager => _modelManagerOverride ??
      (GetIsRegisteredHelper.isRegistered<ModelManagerService>()
          ? GetIsRegisteredHelper.find<ModelManagerService>()
          : null);

  NativeBridgeService? get _nativeBridge => _nativeBridgeOverride ??
      (GetIsRegisteredHelper.isRegistered<NativeBridgeService>()
          ? GetIsRegisteredHelper.find<NativeBridgeService>()
          : null);

  Future<String?> _resolveReadyModelPath() async {
    final manager = _modelManager;
    if (manager == null) return null;
    if (!manager.hasStagedModel && !manager.isChecking.value) {
      await manager.refreshStatus();
    }
    if (!manager.hasStagedModel) return null;
    final path = manager.stagedModelPath.value;
    if (path == null || path.isEmpty) return null;
    return path;
  }

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    lastError = null;
    lastCallTimedOutOrLostComm = false;
    final modelPath = await _resolveReadyModelPath();
    if (modelPath == null) {
      return const AIResponse(
        rawText: '',
        providerName: 'on-device (not staged)',
        isAvailable: false,
        unavailableReason:
            'No on-device AI model downloaded; used rule-based planner.',
      );
    }

    final bridge = _nativeBridge;
    if (bridge == null) {
      lastCallTimedOutOrLostComm = true;
      lastError = 'Native Android bridge unavailable.';
      return const AIResponse(
        rawText: '',
        providerName: 'Gemma 4 E2B',
        isAvailable: false,
        unavailableReason:
            'On-device model is staged, but the Android inference bridge is unavailable; used rule-based planner.',
      );
    }

    final sw = Stopwatch()..start();
    try {
      final result = await bridge
          .generateLocalAiText(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            modelPath: modelPath,
            temperature: 0.2,
          )
          .timeout(planTimeout);
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;

      final text = result['text']?.toString().trim() ?? '';
      final backend = result['backend']?.toString().trim();
      if (backend != null && backend.isNotEmpty) {
        _modelManager?.activeBackendLabel.value = backend;
      }
      if (text.isEmpty) {
        lastError = 'Empty response from on-device model.';
        return AIResponse(
          rawText: '',
          providerName: 'Gemma 4 E2B (${backend ?? 'litert-lm'})',
          isAvailable: false,
          unavailableReason:
              'On-device model returned an empty response; used rule-based planner.',
        );
      }
      return AIResponse(
        rawText: text,
        providerName:
            'Gemma 4 E2B (${backend?.isNotEmpty == true ? backend : 'litert-lm'})',
        isAvailable: true,
      );
    } on TimeoutException {
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;
      lastCallTimedOutOrLostComm = true;
      lastError =
          'On-device model exceeded ${planTimeout.inSeconds}s timeout.';
      return const AIResponse(
        rawText: '',
        providerName: 'Gemma 4 E2B',
        isAvailable: false,
        unavailableReason:
            'On-device model took too long to respond; used rule-based planner.',
      );
    } on NativeBridgeException catch (e) {
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;
      lastCallTimedOutOrLostComm = true;
      lastError = e.message;
      return AIResponse(
        rawText: '',
        providerName: 'Gemma 4 E2B',
        isAvailable: false,
        unavailableReason: e.isNotImplemented
            ? 'On-device model is staged, but native LiteRT-LM runtime is unavailable here; used rule-based planner.'
            : 'On-device model lost communication (${e.message}); used rule-based planner.',
      );
    } catch (e) {
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;
      lastCallTimedOutOrLostComm = true;
      lastError = e.toString();
      return AIResponse(
        rawText: '',
        providerName: 'Gemma 4 E2B',
        isAvailable: false,
        unavailableReason:
            'On-device model inference failed ($e); used rule-based planner.',
      );
    }
  }

  @override
  Future<ProposedAction?> proposeNextAction({
    required String objective,
    required ScreenSnapshot screen,
    required List<String> recentSteps,
    String? screenshotPath,
  }) async {
    lastError = null;
    lastCallTimedOutOrLostComm = false;
    final modelPath = await _resolveReadyModelPath();
    final bridge = _nativeBridge;
    if (modelPath == null || bridge == null) {
      lastCallTimedOutOrLostComm = bridge == null && modelPath != null;
      return null;
    }

    final nodeLines = screen.elements
        .take(30)
        .map(
          (ElementRef e) =>
              '- id=${e.nodeId}, label="${e.label}", clickable=${e.clickable}, editable=${e.editable}, center=(${e.bounds.centerX.round()},${e.bounds.centerY.round()})',
        )
        .join('\n');

    final promptText = '''
You are an autonomous Android QA testing agent.
Testing objective: "${objective.isEmpty ? 'Explore app and find bugs' : objective}"
Current screen: package=${screen.packageName}, title="${screen.title}", size=${screen.screenWidth}x${screen.screenHeight}
Recent steps: ${recentSteps.isEmpty ? 'none' : recentSteps.join(' -> ')}
Accessibility nodes (${screen.elements.length}):
${nodeLines.isEmpty ? '(none exposed)' : nodeLines}

Return ONLY valid JSON for the single next action:
{
  "action": "tap" | "type" | "scroll" | "back" | "done",
  "nodeId": "optional nodeId from list",
  "x": 0-1000 normalized X coordinate,
  "y": 0-1000 normalized Y coordinate,
  "text": "text to type if action is type",
  "reason": "short explanation"
}
Rules:
- Never pay money, delete accounts, or bypass OTP/CAPTCHA.
- Prefer nodeId when available; otherwise provide normalized x,y (0..1000).
''';

    final sw = Stopwatch()..start();
    try {
      final result = await bridge
          .generateLocalAiText(
            systemPrompt: 'Output strict JSON only. No markdown fences.',
            userPrompt: promptText,
            modelPath: modelPath,
            imagePath: screenshotPath,
            temperature: 0.2,
          )
          .timeout(stepTimeout);
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;

      final raw = result['text']?.toString().trim() ?? '';
      if (raw.isEmpty) return null;
      return GroqAiProvider.parseProposedAction(raw, screen);
    } on TimeoutException {
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;
      lastCallTimedOutOrLostComm = true;
      lastError = 'On-device step exceeded ${stepTimeout.inSeconds}s timeout.';
      return null;
    } on NativeBridgeException catch (e) {
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;
      lastCallTimedOutOrLostComm = true;
      lastError = e.message;
      return null;
    } catch (e) {
      sw.stop();
      lastLatencyMs = sw.elapsedMilliseconds;
      lastCallTimedOutOrLostComm = true;
      lastError = e.toString();
      return null;
    }
  }
}

/// The user's "cloud AI" switch. Off unless the app state says otherwise.
bool _cloudSwitchIsOn() =>
    GetIsRegisteredHelper.isRegistered<TestPilotStateService>() &&
    GetIsRegisteredHelper.find<TestPilotStateService>().preferCloudAi.value;

/// Composite [AIProvider]: the on-device model, with cloud AI in front of it
/// only while the user's cloud switch is on. Switch off means no cloud call.
class CompositePlannerAIProvider implements AIProvider {
  CompositePlannerAIProvider({
    required this.onDeviceProvider,
    this.cloudProvider,
    bool Function()? cloudEnabled,
  }) : _cloudEnabled = cloudEnabled ?? _cloudSwitchIsOn;

  final AIProvider onDeviceProvider;
  final AIProvider? cloudProvider;
  final bool Function() _cloudEnabled;

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    if (cloudProvider != null && _cloudEnabled()) {
      final cloud = await cloudProvider!.generate(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
      );
      if (cloud.isAvailable) return cloud;
    }
    return onDeviceProvider.generate(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );
  }
}

/// Composite [AiActionAdvisor] with the same rule for the next test action.
class CompositeActionAdvisor implements AiActionAdvisor {
  CompositeActionAdvisor({
    required this.primary,
    this.cloud,
    bool Function()? cloudEnabled,
  }) : _cloudEnabled = cloudEnabled ?? _cloudSwitchIsOn;

  final AiActionAdvisor primary;
  final AiActionAdvisor? cloud;
  final bool Function() _cloudEnabled;

  @override
  Future<ProposedAction?> proposeNextAction({
    required String objective,
    required ScreenSnapshot screen,
    required List<String> recentSteps,
    String? screenshotPath,
  }) async {
    if (cloud != null && _cloudEnabled()) {
      final action = await cloud!.proposeNextAction(
        objective: objective,
        screen: screen,
        recentSteps: recentSteps,
        screenshotPath: screenshotPath,
      );
      if (action != null) return action;
    }
    return primary.proposeNextAction(
      objective: objective,
      screen: screen,
      recentSteps: recentSteps,
      screenshotPath: screenshotPath,
    );
  }
}

/// Small wrapper around GetX lookup so this module stays easy to unit-test.
abstract final class GetIsRegisteredHelper {
  static bool isRegistered<T>() => Get.isRegistered<T>();
  static T find<T>() => Get.find<T>();
}
