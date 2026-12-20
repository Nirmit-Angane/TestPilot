import 'dart:async';

import 'package:get/get.dart';

import '../../../core/services/native_bridge_service.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../engine/explorer/explorer.dart';
import '../../../engine/perception/screen_model.dart';
import '../../ai_setup/services/model_manager_service.dart';
import '../validators/output_validator.dart';
import 'ai_provider.dart';
import 'groq_ai_provider.dart';

/// On-device Gemma 4 E2B provider backed by Android `LocalLlmManager` (LiteRT-LM).
///
/// Enforces bounded latency ([planTimeout] / [stepTimeout]) so if the on-device
/// model loses communication or runs too slow, callers can seamlessly switch
/// to cloud AI without the user noticing.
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

/// Composite [AIProvider] that runs the on-device model first and seamlessly
/// switches to cloud AI ([cloudFallbackProvider]) whenever the on-device model
/// loses communication, times out (too slow), or produces invalid JSON.
class CompositePlannerAIProvider implements AIProvider {
  CompositePlannerAIProvider({
    required this.onDeviceProvider,
    this.cloudFallbackProvider,
    this.validator = const OutputValidator(),
    this.cooldown = const Duration(seconds: 60),
    DateTime Function()? clock,
    bool Function()? preferCloudFirst,
  })  : _clock = clock ?? DateTime.now,
        _preferCloudFirst = preferCloudFirst ?? _defaultPreferCloudFirst;

  final AIProvider onDeviceProvider;
  final AIProvider? cloudFallbackProvider;
  final OutputValidator validator;
  final Duration cooldown;
  final DateTime Function() _clock;
  final bool Function() _preferCloudFirst;

  DateTime? _preferCloudUntil;

  static bool _defaultPreferCloudFirst() =>
      GetIsRegisteredHelper.isRegistered<TestPilotStateService>() &&
      GetIsRegisteredHelper.find<TestPilotStateService>().preferCloudAi.value;

  bool get isCloudCooldownActive =>
      _preferCloudUntil != null && _clock().isBefore(_preferCloudUntil!);

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    if ((_preferCloudFirst() || isCloudCooldownActive) &&
        cloudFallbackProvider != null) {
      final fastCloud = await cloudFallbackProvider!.generate(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
      );
      if (fastCloud.isAvailable) {
        return fastCloud;
      }
      _preferCloudUntil = null;
    }

    final localRes = await onDeviceProvider.generate(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );

    if (localRes.isAvailable) {
      try {
        validator.validateJson(localRes.rawText, source: 'ai');
        return localRes;
      } on FormatException {
        // Local output wasn't valid plan JSON; try cloud seamlessly before failing.
      }
    }

    if (cloudFallbackProvider != null) {
      final cloudRes = await cloudFallbackProvider!.generate(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
      );
      if (cloudRes.isAvailable) {
        final dev = onDeviceProvider;
        if (dev is OnDeviceAiProvider && dev.lastCallTimedOutOrLostComm) {
          _preferCloudUntil = _clock().add(cooldown);
        }
        return cloudRes;
      }
    }

    return localRes;
  }
}

/// Composite [AiActionAdvisor] that prefers on-device LiteRT-LM and seamlessly
/// switches to cloud AI ([fallback]) if the on-device model loses communication
/// or exceeds its latency timeout, keeping the fallback sticky for [cooldown]
/// so subsequent steps stay responsive without the user noticing any delay.
class CompositeActionAdvisor implements AiActionAdvisor {
  CompositeActionAdvisor({
    required this.primary,
    this.fallback,
    this.cooldown = const Duration(seconds: 60),
    DateTime Function()? clock,
    bool Function()? preferCloudFirst,
  })  : _clock = clock ?? DateTime.now,
        _preferCloudFirst = preferCloudFirst ?? _defaultPreferCloudFirst;

  final AiActionAdvisor primary;
  final AiActionAdvisor? fallback;
  final Duration cooldown;
  final DateTime Function() _clock;
  final bool Function() _preferCloudFirst;

  DateTime? _preferFallbackUntil;

  static bool _defaultPreferCloudFirst() =>
      GetIsRegisteredHelper.isRegistered<TestPilotStateService>() &&
      GetIsRegisteredHelper.find<TestPilotStateService>().preferCloudAi.value;

  bool get isCloudCooldownActive =>
      _preferFallbackUntil != null && _clock().isBefore(_preferFallbackUntil!);

  @override
  Future<ProposedAction?> proposeNextAction({
    required String objective,
    required ScreenSnapshot screen,
    required List<String> recentSteps,
    String? screenshotPath,
  }) async {
    if ((_preferCloudFirst() || isCloudCooldownActive) && fallback != null) {
      final cloudFirst = await fallback!.proposeNextAction(
        objective: objective,
        screen: screen,
        recentSteps: recentSteps,
        screenshotPath: screenshotPath,
      );
      if (cloudFirst != null) return cloudFirst;
      _preferFallbackUntil = null;
    }

    final localAction = await primary.proposeNextAction(
      objective: objective,
      screen: screen,
      recentSteps: recentSteps,
      screenshotPath: screenshotPath,
    );
    if (localAction != null) return localAction;

    if (fallback != null) {
      final cloudAction = await fallback!.proposeNextAction(
        objective: objective,
        screen: screen,
        recentSteps: recentSteps,
        screenshotPath: screenshotPath,
      );
      if (cloudAction != null) {
        final dev = primary;
        if (dev is OnDeviceAiProvider && dev.lastCallTimedOutOrLostComm) {
          _preferFallbackUntil = _clock().add(cooldown);
        }
        return cloudAction;
      }
    }

    return null;
  }
}

/// Small wrapper around GetX lookup so this module stays easy to unit-test.
abstract final class GetIsRegisteredHelper {
  static bool isRegistered<T>() => Get.isRegistered<T>();
  static T find<T>() => Get.find<T>();
}
