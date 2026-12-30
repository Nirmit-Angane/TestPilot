import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/engine/safety/credential_masker.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/engine/explorer/explorer.dart';
import 'package:testpilot/engine/perception/perception.dart';
import 'package:testpilot/engine/perception/screen_model.dart';
import 'package:testpilot/features/ai_planner/controllers/ai_planner_controller.dart';
import 'package:testpilot/features/ai_planner/services/ai_provider.dart';
import 'package:testpilot/features/ai_planner/services/groq_ai_provider.dart';
import 'package:testpilot/features/ai_planner/services/on_device_ai_provider.dart';
import 'package:testpilot/features/ai_planner/services/scenario_generator.dart';
import 'package:testpilot/features/ai_planner/services/test_instruction_parser.dart';
import 'package:testpilot/features/ai_planner/validators/output_validator.dart';
import 'package:testpilot/features/ai_planner/validators/safety_guard.dart';
import 'package:testpilot/features/ai_setup/services/model_manager_service.dart';

class _FakeAiProvider implements AIProvider {
  _FakeAiProvider(this._responses);
  final List<String> _responses;
  int calls = 0;

  @override
  Future<AIResponse> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final idx = calls < _responses.length ? calls : _responses.length - 1;
    calls++;
    return AIResponse(
      rawText: _responses[idx],
      providerName: 'fake-on-device',
      isAvailable: true,
    );
  }
}

void main() {
  group('AI Test Planner', () {
    test('TestInstructionParser detects login and edge-case hints', () {
      const parser = TestInstructionParser();
      final parsed = parser.parse(
        objective: 'Test login with invalid email and empty inputs',
        categories: const <TestCategory>[TestCategory.functional],
      );
      expect(parsed.detectedFlows, contains('Login'));
      expect(parsed.includeInvalidInputs, isTrue);
      expect(parsed.includeEmptyInputs, isTrue);
    });

    test('OutputValidator validates structured JSON and rejects malformed JSON', () {
      const validator = OutputValidator();
      const validJson = '''
      {
        "objective": "Validate login functionality",
        "scenarios": [
          {
            "name": "Valid login",
            "priority": "high",
            "steps": [
              {"action": "Enter valid email", "expected": "Email field accepts input"}
            ]
          }
        ]
      }
      ''';

      final parsed = validator.validateJson(validJson);
      expect(parsed.objective, equals('Validate login functionality'));
      expect(parsed.scenarios, hasLength(1));
      expect(parsed.scenarios.first.steps.first.action, equals('Enter valid email'));

      expect(() => validator.validateJson('not json'), throwsFormatException);
    });

    test('SafetyGuard blocks financial and OTP-bypass actions', () {
      final guard = SafetyGuard();
      expect(guard.evaluateAction('Tap Continue').allowed, isTrue);
      expect(guard.evaluateAction('Complete purchase via real payment').allowed, isFalse);
      expect(guard.evaluateAction('Attempt to bypass OTP screen').allowed, isFalse);
    });

    test('ScenarioGenerator retries once on invalid JSON then falls back to RuleBasedPlanner', () async {
      final failingProvider = _FakeAiProvider(<String>['{bad', '{still bad']);
      final generator = ScenarioGenerator(aiProvider: failingProvider);

      final result = await generator.generate(
        objective: 'Test login with valid and invalid credentials',
        categories: const <TestCategory>[
          TestCategory.functional,
          TestCategory.inputValidation,
        ],
      );

      expect(failingProvider.calls, equals(2));
      expect(result.usedRuleBasedFallback, isTrue);
      expect(result.scenarios, isNotEmpty);
      expect(result.scenarios.first.source, equals('rule_based'));
    });

    test('ScenarioGenerator uses AI plan when valid JSON is returned', () async {
      final goodProvider = _FakeAiProvider(<String>[
        '{"objective":"Test login","scenarios":[{"name":"Valid login","priority":"high","steps":[{"action":"Enter email","expected":"Accepted"}]}]}',
      ]);
      final generator = ScenarioGenerator(aiProvider: goodProvider);

      final result = await generator.generate(
        objective: 'Test login',
        categories: const <TestCategory>[TestCategory.functional],
      );

      expect(goodProvider.calls, equals(1));
      expect(result.usedRuleBasedFallback, isFalse);
      expect(result.scenarios.first.source, equals('ai'));
    });

    test('AiPlannerController uses OnDeviceAiProvider when model is staged', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      Get.reset();
      Get.testMode = true;
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final tempDir = await Directory.systemTemp.createTemp('testpilot_planner_');
      final modelsDir = Directory('${tempDir.path}/models')..createSync(recursive: true);
      final modelFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm');
      await modelFile.writeAsBytes(List<int>.filled(64, 1));

      const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodGetModelDownloadStatus:
            return <String, Object?>{'state': 'idle'};
          case ChannelConstants.methodLoadLocalModel:
            return <String, Object?>{
              'loaded': true,
              'backend': 'GPU',
              'modelPath': modelFile.path,
            };
          case ChannelConstants.methodGenerateLocalAiText:
            return <String, Object?>{
              'text': '''Here is the plan:
```json
{
  "objective": "Test shopping checkout flow",
  "scenarios": [
    {
      "name": "Add item to cart and check badge",
      "priority": "high",
      "steps": [
        {"action": "Tap Add to Cart", "expected": "Cart badge increments to 1"}
      ]
    }
  ]
}
```''',
              'backend': 'GPU',
              'latencyMs': 420,
            };
          default:
            throw MissingPluginException('Unmocked ${call.method}');
        }
      });

      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        Get.reset();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final bridge = Get.put<NativeBridgeService>(NativeBridgeService());
      final manager = Get.put<ModelManagerService>(
        ModelManagerService(
          nativeBridge: bridge,
          modelsDirectoryResolver: () async => modelsDir,
          defaultSpec: const OnDeviceModelSpec(
            id: 'decision-llm',
            fileName: 'gemma-4-E2B-it.litertlm',
            displaySizeGb: '2.5 GB',
            expectedSizeBytes: 64,
            minFreeStorageBytes: 4294967296,
            runtimeLabel: 'litert-lm',
          ),
        ),
      );

      final controller = AiPlannerController(
        aiProvider: CompositePlannerAIProvider(
          onDeviceProvider: OnDeviceAiProvider(
            modelManager: manager,
            nativeBridge: bridge,
          ),
        ),
      );

      await controller.generatePlan(
        objective: 'Test shopping checkout flow',
        categories: const <TestCategory>[TestCategory.functional],
      );

      expect(manager.hasStagedModel, isTrue);
      expect(controller.usedRuleBasedFallback.value, isFalse);
      expect(controller.diagnosticNote.value, isNull);
      expect(controller.providerName.value, equals('Gemma 4 E2B (GPU)'));
      expect(controller.scenarios, hasLength(1));
      expect(controller.scenarios.first.source, equals('ai'));
    });

    test('E: cloud switch off, slow on-device planner never calls the cloud', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      Get.reset();
      Get.testMode = true;
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final tempDir = await Directory.systemTemp.createTemp('testpilot_slow_');
      final modelsDir = Directory('${tempDir.path}/models')..createSync(recursive: true);
      final modelFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm');
      await modelFile.writeAsBytes(List<int>.filled(64, 1));

      int onDeviceGenerateCalls = 0;
      const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodGetModelDownloadStatus:
            return <String, Object?>{'state': 'idle'};
          case ChannelConstants.methodLoadLocalModel:
            return <String, Object?>{
              'loaded': true,
              'backend': 'CPU',
              'modelPath': modelFile.path,
            };
          case ChannelConstants.methodGenerateLocalAiText:
            onDeviceGenerateCalls += 1;
            await Future<void>.delayed(const Duration(milliseconds: 250));
            return <String, Object?>{'text': '{}', 'backend': 'CPU'};
          default:
            throw MissingPluginException('Unmocked ${call.method}');
        }
      });

      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        Get.reset();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final bridge = Get.put<NativeBridgeService>(NativeBridgeService());
      final manager = Get.put<ModelManagerService>(
        ModelManagerService(
          nativeBridge: bridge,
          modelsDirectoryResolver: () async => modelsDir,
          defaultSpec: const OnDeviceModelSpec(
            id: 'decision-llm',
            fileName: 'gemma-4-E2B-it.litertlm',
            displaySizeGb: '2.5 GB',
            expectedSizeBytes: 64,
            minFreeStorageBytes: 4294967296,
            runtimeLabel: 'litert-lm',
          ),
        ),
      );

      final cloudBackup = _FakeAiProvider(<String>[
        '{"objective":"Test login","scenarios":[{"name":"Cloud login check","priority":"high","steps":[{"action":"Tap Login","expected":"Logs in"}]}]}',
      ]);

      final composite = CompositePlannerAIProvider(
        onDeviceProvider: OnDeviceAiProvider(
          modelManager: manager,
          nativeBridge: bridge,
          planTimeout: const Duration(milliseconds: 50),
        ),
        cloudProvider: cloudBackup,
      );

      final controller = AiPlannerController(aiProvider: composite);
      await controller.generatePlan(
        objective: 'Test login',
        categories: const <TestCategory>[TestCategory.functional],
      );

      expect(onDeviceGenerateCalls, equals(1));
      expect(cloudBackup.calls, equals(0));
      expect(controller.usedRuleBasedFallback.value, isTrue);
    });

    test('E: cloud switch off, failing on-device advisor never calls the cloud', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      Get.reset();
      Get.testMode = true;
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final tempDir = await Directory.systemTemp.createTemp('testpilot_lost_');
      final modelsDir = Directory('${tempDir.path}/models')..createSync(recursive: true);
      final modelFile = File('${modelsDir.path}/gemma-4-E2B-it.litertlm');
      await modelFile.writeAsBytes(List<int>.filled(64, 1));

      const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodGetModelDownloadStatus:
            return <String, Object?>{'state': 'idle'};
          case ChannelConstants.methodLoadLocalModel:
            return <String, Object?>{
              'loaded': true,
              'backend': 'GPU',
              'modelPath': modelFile.path,
            };
          case ChannelConstants.methodGenerateLocalAiText:
            throw PlatformException(
              code: 'local_model_inference_failed',
              message: 'Lost connection to inference engine',
            );
          default:
            throw MissingPluginException('Unmocked ${call.method}');
        }
      });

      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        Get.reset();
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final bridge = Get.put<NativeBridgeService>(NativeBridgeService());
      final manager = Get.put<ModelManagerService>(
        ModelManagerService(
          nativeBridge: bridge,
          modelsDirectoryResolver: () async => modelsDir,
          defaultSpec: const OnDeviceModelSpec(
            id: 'decision-llm',
            fileName: 'gemma-4-E2B-it.litertlm',
            displaySizeGb: '2.5 GB',
            expectedSizeBytes: 64,
            minFreeStorageBytes: 4294967296,
            runtimeLabel: 'litert-lm',
          ),
        ),
      );
      await manager.refreshStatus();

      final cloudAdvisor = _FakeActionAdvisor(
        const ProposedAction(
          actionType: ExplorerActionType.tap,
          tapX: 120,
          tapY: 240,
          reason: 'Cloud GPT fallback tap',
        ),
      );

      final advisor = CompositeActionAdvisor(
        primary: OnDeviceAiProvider(
          modelManager: manager,
          nativeBridge: bridge,
        ),
        cloud: cloudAdvisor,
      );

      final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
        'packageName': 'com.example.app',
        'activityName': 'com.example.app.HomeActivity',
        'screenWidth': 1080,
        'screenHeight': 2400,
        'imeVisible': false,
        'nodes': <Map<String, Object?>>[],
      });

      final action = await advisor.proposeNextAction(
        objective: 'Tap continue',
        screen: screen,
        recentSteps: const <String>[],
      );

      expect(action, isNull);
      expect(cloudAdvisor.calls, equals(0));
    });

    test('E: the cloud provider masks the test account in what it sends', () async {
      final sent = <String>[];
      final cloud = GroqAiProvider(
        apiKeyOverride: 'sk-unit-test',
        masker: () =>
            const CredentialMasker(secrets: <String>['Buggy1234']),
        httpClientFactory: () => _RecordingHttpClient(sent),
      );
      final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
        'nodes': <Map<String, Object?>>[],
      });

      await cloud.generate(
        systemPrompt: 'system Buggy1234',
        userPrompt: 'log in with Buggy1234',
      );
      await cloud.proposeNextAction(
        objective: 'use Buggy1234',
        screen: screen,
        recentSteps: const <String>['typed Buggy1234'],
      );

      expect(sent, hasLength(2));
      expect(sent.join(), isNot(contains('Buggy1234')));
    });

    test('preferCloudFirst runs cloud AI before on-device model without invoking local model', () async {
      final localProvider = _FakeAiProvider(<String>[
        '{"objective":"Local","scenarios":[{"name":"Local plan","priority":"high","steps":[{"action":"Tap","expected":"Done"}]}]}',
      ]);
      final cloudProvider = _FakeAiProvider(<String>[
        '{"objective":"Cloud","scenarios":[{"name":"Cloud fast plan","priority":"high","steps":[{"action":"Tap","expected":"Done"}]}]}',
      ]);

      final composite = CompositePlannerAIProvider(
        onDeviceProvider: localProvider,
        cloudProvider: cloudProvider,
        cloudEnabled: () => true,
      );

      final result = await ScenarioGenerator(aiProvider: composite).generate(
        objective: 'Test app',
        categories: const <TestCategory>[TestCategory.functional],
      );

      expect(cloudProvider.calls, equals(1));
      expect(localProvider.calls, equals(0));
      expect(result.usedRuleBasedFallback, isFalse);
      expect(result.scenarios.first.name, equals('Cloud fast plan'));

      final localAdvisor = _FakeActionAdvisor(
        const ProposedAction(
          actionType: ExplorerActionType.tap,
          tapX: 10,
          tapY: 20,
          reason: 'Local tap',
        ),
      );
      final cloudAdvisor = _FakeActionAdvisor(
        const ProposedAction(
          actionType: ExplorerActionType.tap,
          tapX: 30,
          tapY: 40,
          reason: 'Cloud fast tap',
        ),
      );
      final advisor = CompositeActionAdvisor(
        primary: localAdvisor,
        cloud: cloudAdvisor,
        cloudEnabled: () => true,
      );
      final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
        'packageName': 'com.example.app',
        'activityName': 'com.example.app.HomeActivity',
        'screenWidth': 1080,
        'screenHeight': 2400,
        'imeVisible': false,
        'nodes': <Map<String, Object?>>[],
      });
      final chosen = await advisor.proposeNextAction(
        objective: 'Tap button',
        screen: screen,
        recentSteps: const <String>[],
      );
      expect(chosen?.reason, equals('Cloud fast tap'));
      expect(cloudAdvisor.calls, equals(1));
      expect(localAdvisor.calls, equals(0));
    });
  });
}

class _FakeActionAdvisor implements AiActionAdvisor {
  _FakeActionAdvisor(this.action);

  final ProposedAction? action;
  int calls = 0;

  @override
  Future<ProposedAction?> proposeNextAction({
    required String objective,
    required ScreenSnapshot screen,
    required List<String> recentSteps,
    String? screenshotPath,
  }) async {
    calls += 1;
    return action;
  }
}

class _RecordingHttpClient implements HttpClient {
  _RecordingHttpClient(this.sent);
  final List<String> sent;

  @override
  Future<HttpClientRequest> postUrl(Uri url) async => _RecordingRequest(sent);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _RecordingRequest implements HttpClientRequest {
  _RecordingRequest(this.sent);
  final List<String> sent;

  @override
  final HttpHeaders headers = _NoHeaders();

  @override
  void write(Object? object) => sent.add('$object');

  @override
  Future<HttpClientResponse> close() async => throw const SocketException('offline');

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _NoHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
