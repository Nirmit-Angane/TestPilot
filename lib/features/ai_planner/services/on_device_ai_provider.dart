import 'dart:async';

import 'package:get/get.dart';

import '../../../core/services/native_bridge_service.dart';
import '../../../engine/perception/screen_model.dart';
import '../../../engine/explorer/explorer.dart';
import '../../ai_setup/services/model_manager_service.dart';
import 'ai_provider.dart';
import 'groq_ai_provider.dart';

/// On-device Gemma 4 E2B provider backed by Android `LocalLlmManager` (LiteRT-LM).
///
/// Automatically checks [ModelManagerService] for a verified staged model and
/// invokes `generateLocalAiText` via [NativeBridgeService] without requiring
/// manual file selection or cloud API keys.
class OnDeviceAiProvider implements AIProvider, AiActionAdvisor {
  OnDeviceAiProvider({
    ModelManagerService? modelManager,
    NativeBridgeService? nativeBridge,
  })  : _modelManagerOverride = modelManager,
        _nativeBridgeOverride = nativeBridge;

  final ModelManagerService? _modelManagerOverride;
  final NativeBridgeService? _nativeBridgeOverride;

  String? lastError;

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
      lastError = 'Native Android bridge unavailable.';
      return AIResponse(
        rawText: '',
        providerName: 'Gemma 4 E2B',
        isAvailable: false,
        unavailableReason:
            'On-device model is staged, but the Android inference bridge is unavailable; used rule-based planner.',
      );
    }

    try {
      final result = await bridge.generateLocalAiText(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
        modelPath: modelPath,
        temperature: 0.2,
      );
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
    } on NativeBridgeException catch (e) {
      lastError = e.message;
      return AIResponse(
        rawText: '',
        providerName: 'Gemma 4 E2B',
        isAvailable: false,
        unavailableReason: e.isNotImplemented
            ? 'On-device model is staged, but native LiteRT-LM runtime is unavailable here; used rule-based planner.'
            : 'On-device model inference failed (${e.message}); used rule-based planner.',
      );
    } catch (e) {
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
    final modelPath = await _resolveReadyModelPath();
    final bridge = _nativeBridge;
    if (modelPath == null || bridge == null) return null;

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

    try {
      final result = await bridge.generateLocalAiText(
        systemPrompt: 'Output strict JSON only. No markdown fences.',
        userPrompt: promptText,
        modelPath: modelPath,
        imagePath: screenshotPath,
        temperature: 0.2,
      );
      final raw = result['text']?.toString().trim() ?? '';
      if (raw.isEmpty) return null;
      return GroqAiProvider.parseProposedAction(raw, screen);
    } on NativeBridgeException catch (e) {
      lastError = e.message;
      return null;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }
}

/// Composite [AIProvider] that prefers the on-device LiteRT-LM model first,
/// then optional developer cloud fallback (Groq), before rule-based fallback.
class CompositePlannerAIProvider implements AIProvider {
  CompositePlannerAIProvider({
    required this.onDeviceProvider,
    this.cloudFallbackProvider,
  });

  final AIProvider onDeviceProvider;
  final AIProvider? cloudFallbackProvider;

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final localRes = await onDeviceProvider.generate(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
    );
    if (localRes.isAvailable) {
      return localRes;
    }

    if (cloudFallbackProvider != null) {
      final cloudRes = await cloudFallbackProvider!.generate(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
      );
      if (cloudRes.isAvailable) {
        return cloudRes;
      }
    }

    return localRes;
  }
}

/// Composite [AiActionAdvisor] preferring on-device LiteRT-LM over cloud fallback.
class CompositeActionAdvisor implements AiActionAdvisor {
  CompositeActionAdvisor({
    required this.primary,
    this.fallback,
  });

  final AiActionAdvisor primary;
  final AiActionAdvisor? fallback;

  @override
  Future<ProposedAction?> proposeNextAction({
    required String objective,
    required ScreenSnapshot screen,
    required List<String> recentSteps,
    String? screenshotPath,
  }) async {
    final first = await primary.proposeNextAction(
      objective: objective,
      screen: screen,
      recentSteps: recentSteps,
      screenshotPath: screenshotPath,
    );
    if (first != null) return first;
    return fallback?.proposeNextAction(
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
