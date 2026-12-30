import 'dart:convert';
import 'dart:io';

import 'package:get/get.dart';

import '../../../core/services/storage_service.dart';
import '../../../core/services/testpilot_state_service.dart';
import '../../../engine/explorer/explorer.dart';
import '../../../engine/perception/screen_model.dart';
import '../../../engine/safety/credential_masker.dart';
import 'ai_provider.dart';

/// Interface for an AI model that proposes the next UI action during a test.
abstract class AiActionAdvisor {
  Future<ProposedAction?> proposeNextAction({
    required String objective,
    required ScreenSnapshot screen,
    required List<String> recentSteps,
    String? screenshotPath,
  });
}

/// Cloud AI fallback adapter supporting Groq (`gsk_...`, including `gpt-oss-120b`
/// and `qwen3.8`) and OpenAI GPT (`sk-...`, `gpt-4o-mini`) endpoints.
///
/// Reads the API key from `flutter_secure_storage` (`groq_api_key` / `openai_api_key`)
/// or `--dart-define=GROQ_API_KEY=...` / `--dart-define=OPENAI_API_KEY=...`
/// so no secret is ever committed to source.
class GroqAiProvider implements AIProvider, AiActionAdvisor {
  GroqAiProvider({
    this.storageService,
    this.apiKeyOverride,
    CredentialMasker Function()? masker,
    HttpClient Function()? httpClientFactory,
  }) : _masker = masker ?? _savedAccountMasker,
       _httpClientFactory = httpClientFactory ?? HttpClient.new;

  static const String secureStorageKey = 'groq_api_key';
  static const String openaiSecureStorageKey = 'openai_api_key';
  static const String _compileTimeKey = String.fromEnvironment('GROQ_API_KEY');
  static const String _compileTimeOpenAiKey =
      String.fromEnvironment('OPENAI_API_KEY');
  static const String _groqEndpoint =
      'https://api.groq.com/openai/v1/chat/completions';
  static const String _groqModelsEndpoint =
      'https://api.groq.com/openai/v1/models';
  static const String _openaiEndpoint =
      'https://api.openai.com/v1/chat/completions';
  static const String _defaultTextModel = 'qwen/qwen3.8-27b';
  static const String _defaultVisionModel = 'qwen/qwen3.8-27b';
  static const String _defaultOpenAiModel = 'gpt-4o-mini';

  final StorageService? storageService;
  final String? apiKeyOverride;

  /// Hides the test account before anything is sent to the cloud.
  final CredentialMasker Function() _masker;

  static CredentialMasker _savedAccountMasker() =>
      Get.isRegistered<TestPilotStateService>()
      ? Get.find<TestPilotStateService>().credentialMasker
      : const CredentialMasker();
  final HttpClient Function() _httpClientFactory;

  String? _cachedTextModel;
  String? _cachedVisionModel;
  String? lastError;

  bool _isOpenAiKey(String key) => key.startsWith('sk-');

  Future<String?> resolveApiKey() async {
    if (apiKeyOverride != null && apiKeyOverride!.trim().isNotEmpty) {
      return apiKeyOverride!.trim();
    }
    try {
      final stored = await storageService?.secureStorage.read(
        key: secureStorageKey,
      );
      if (stored != null && stored.trim().isNotEmpty) {
        return stored.trim();
      }
      final storedOpenAi = await storageService?.secureStorage.read(
        key: openaiSecureStorageKey,
      );
      if (storedOpenAi != null && storedOpenAi.trim().isNotEmpty) {
        return storedOpenAi.trim();
      }
    } catch (_) {
      // Ignore secure storage read errors in host tests.
    }
    if (_compileTimeKey.trim().isNotEmpty) {
      return _compileTimeKey.trim();
    }
    if (_compileTimeOpenAiKey.trim().isNotEmpty) {
      return _compileTimeOpenAiKey.trim();
    }
    return null;
  }

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final apiKey = await resolveApiKey();
    if (apiKey == null) {
      return const AIResponse(
        rawText: '',
        providerName: 'cloud (no key)',
        isAvailable: false,
      );
    }

    final masker = _masker();
    final safeSystem = masker.mask(systemPrompt);
    final safeUser = masker.mask(userPrompt);

    try {
      final model = await _resolveModel(apiKey: apiKey, vision: false);
      final text = await _postChatCompletion(
        apiKey: apiKey,
        model: model,
        messages: <Map<String, Object?>>[
          <String, Object?>{'role': 'system', 'content': safeSystem},
          <String, Object?>{'role': 'user', 'content': safeUser},
        ],
      );
      final label = _isOpenAiKey(apiKey) ? 'openai/$model' : 'groq/$model';
      return AIResponse(
        rawText: text ?? '',
        providerName: label,
        isAvailable: text != null && text.isNotEmpty,
      );
    } catch (e) {
      lastError = e.toString();
      return const AIResponse(
        rawText: '',
        providerName: 'cloud (error)',
        isAvailable: false,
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
    final apiKey = await resolveApiKey();
    if (apiKey == null) return null;

    final masker = _masker();
    final safeObjective = masker.mask(objective);
    final safeTitle = masker.mask(screen.title);
    final safeSteps = masker.maskAll(recentSteps);

    final nodeLines = screen.elements
        .take(30)
        .map(
          (ElementRef e) =>
              '- id=${e.nodeId}, label="${masker.mask(e.label)}", clickable=${e.clickable}, editable=${e.editable}, center=(${e.bounds.centerX.round()},${e.bounds.centerY.round()})',
        )
        .join('\n');

    final promptText = '''
You are an autonomous Android QA testing agent.
Testing objective: "${safeObjective.isEmpty ? 'Explore app and find bugs' : safeObjective}"
Current screen: package=${screen.packageName}, title="$safeTitle", size=${screen.screenWidth}x${screen.screenHeight}
Recent steps: ${safeSteps.isEmpty ? 'none' : safeSteps.join(' -> ')}
Accessibility nodes (${screen.elements.length}):
${nodeLines.isEmpty ? '(none exposed)' : nodeLines}

Return ONLY valid JSON for the single next action:
{
  "action": "tap" | "type" | "scroll" | "back" | "done",
  "nodeId": "optional nodeId from list",
  "x": 0-1000 normalized X coordinate (500 = horizontal center),
  "y": 0-1000 normalized Y coordinate (500 = vertical center),
  "text": "text to type if action is type",
  "reason": "short explanation"
}
Rules:
- Never pay money, delete accounts, or bypass OTP/CAPTCHA.
- If onboarding/welcome screens appear before login, tap Next/Continue/Get Started to reach login.
- Prefer nodeId when available; otherwise provide accurate normalized x,y (0..1000).
''';

    // Privacy rule: never upload device screenshots off the phone to cloud APIs.
    try {
      final model = await _resolveModel(apiKey: apiKey, vision: false);
      final raw = await _postChatCompletion(
        apiKey: apiKey,
        model: model,
        messages: <Map<String, Object?>>[
          <String, Object?>{
            'role': 'system',
            'content': 'Output strict JSON only. No markdown fences.',
          },
          <String, Object?>{'role': 'user', 'content': promptText},
        ],
      );
      if (raw == null || raw.isEmpty) return null;
      final parsed = parseProposedAction(raw, screen);
      if (parsed == null) {
        lastError =
            'Unparseable AI output from $model: ${raw.length > 100 ? raw.substring(0, 100) : raw}';
      }
      return parsed;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  static ProposedAction? parseProposedAction(
    String raw,
    ScreenSnapshot screen,
  ) {
    final cleaned = raw
        .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
        .trim();
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start < 0 || end <= start) return null;

    final decoded = jsonDecode(cleaned.substring(start, end + 1));
    if (decoded is! Map<String, dynamic>) return null;

    final action = decoded['action']?.toString().toLowerCase() ?? '';
    final reason = decoded['reason']?.toString() ?? 'AI-proposed action';
    final nodeId = decoded['nodeId']?.toString();

    ElementRef? matchedNode;
    if (nodeId != null && nodeId.isNotEmpty) {
      for (final el in screen.elements) {
        if (el.nodeId == nodeId) {
          matchedNode = el;
          break;
        }
      }
    }

    final normX = (decoded['x'] as num?)?.toDouble();
    final normY = (decoded['y'] as num?)?.toDouble();
    // A matched node wins: never carry a second, unchecked x/y with it.
    final pixelX = matchedNode == null && normX != null
        ? (normX.clamp(0, 1000) / 1000.0) * screen.screenWidth
        : null;
    final pixelY = matchedNode == null && normY != null
        ? (normY.clamp(0, 1000) / 1000.0) * screen.screenHeight
        : null;

    switch (action) {
      case 'tap':
        if (matchedNode == null && (pixelX == null || pixelY == null)) {
          return null;
        }
        return ProposedAction(
          actionType: ExplorerActionType.tap,
          element: matchedNode,
          tapX: pixelX,
          tapY: pixelY,
          reason: reason,
        );
      case 'type':
        final text = decoded['text']?.toString() ?? '';
        if (text.isEmpty) return null;
        return ProposedAction(
          actionType: ExplorerActionType.type,
          element: matchedNode,
          tapX: pixelX,
          tapY: pixelY,
          text: text,
          reason: reason,
        );
      case 'scroll':
        return ProposedAction(
          actionType: ExplorerActionType.scroll,
          element: matchedNode,
          direction: 'forward',
          reason: reason,
        );
      case 'back':
        return ProposedAction(
          actionType: ExplorerActionType.global,
          globalActionCode: RuleBasedExplorer.globalActionBack,
          reason: reason,
        );
      case 'done':
        return ProposedAction(
          actionType: ExplorerActionType.done,
          reason: reason,
        );
      default:
        return null;
    }
  }

  Future<String?> _postChatCompletion({
    required String apiKey,
    required String model,
    required List<Map<String, Object?>> messages,
  }) async {
    final endpoint = _isOpenAiKey(apiKey) ? _openaiEndpoint : _groqEndpoint;
    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(Uri.parse(endpoint));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode(<String, Object?>{
          'model': model,
          'messages': messages,
          'temperature': 0.1,
          'max_tokens': 512,
        }),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        lastError = 'HTTP ${response.statusCode} ($model): $body';
        return null;
      }
      lastError = null;
      final json = jsonDecode(body);
      if (json is Map<String, dynamic>) {
        final choices = json['choices'] as List<Object?>?;
        if (choices != null && choices.isNotEmpty) {
          final first = choices.first as Map<String, dynamic>?;
          final msg = first?['message'] as Map<String, dynamic>?;
          return msg?['content']?.toString();
        }
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _resolveModel({
    required String apiKey,
    required bool vision,
  }) async {
    if (_isOpenAiKey(apiKey)) {
      return _defaultOpenAiModel;
    }
    if (vision && _cachedVisionModel != null) return _cachedVisionModel!;
    if (!vision && _cachedTextModel != null) return _cachedTextModel!;

    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(_groqModelsEndpoint));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      final response = await request.close().timeout(const Duration(seconds: 10));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final json = jsonDecode(body);
        final data = (json as Map<String, dynamic>?)?['data'] as List<Object?>?;
        if (data != null) {
          final ids = data
              .whereType<Map<String, dynamic>>()
              .map((Map<String, dynamic> m) => m['id']?.toString() ?? '')
              .where((String id) => id.isNotEmpty)
              .toList();

          // Prefer active vision models (Qwen 3.8 / VL / vision / scout / maverick).
          for (final pattern in <String>[
            'qwen3.8',
            'vl',
            'vision',
            'scout',
            'maverick',
          ]) {
            final match = ids.where((String id) => id.toLowerCase().contains(pattern));
            if (match.isNotEmpty) {
              _cachedVisionModel = match.first;
              break;
            }
          }
          // Prefer active text models.
          for (final pattern in <String>[
            'qwen3.8',
            'gpt-oss-120b',
            'llama-3.3-70b',
            'llama-3.1-8b',
            'qwen',
          ]) {
            final match = ids.where((String id) => id.toLowerCase().contains(pattern));
            if (match.isNotEmpty) {
              _cachedTextModel = match.first;
              break;
            }
          }
        }
      }
    } catch (_) {
      // Fall back to defaults below.
    } finally {
      client.close(force: true);
    }

    return vision
        ? (_cachedVisionModel ?? _defaultVisionModel)
        : (_cachedTextModel ?? _defaultTextModel);
  }
}
