import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/app_constants.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late NativeBridgeService service;

  setUp(() {
    service = NativeBridgeService();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('NativeBridgeService', () {
    test('deviceInfo parses Android bridge metadata', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        expect(call.method, ChannelConstants.methodDeviceInfo);
        return <String, Object>{
          'bridgeConnected': true,
          'platform': 'android',
          'manufacturer': 'Google',
          'model': 'sdk_gphone64_x86_64',
          'brand': 'google',
          'device': 'emu64xa',
          'sdkInt': 36,
          'release': '16',
          'packageName': AppConstants.androidApplicationId,
          'supportedAbis': <String>['x86_64'],
          'minSdk': 30,
          'targetSdk': 36,
          'methodChannel': ChannelConstants.nativeMethodChannel,
          'eventChannel': ChannelConstants.nativeEventChannel,
        };
      });

      final info = await service.deviceInfo();
      expect(info.bridgeConnected, isTrue);
      expect(info.platform, equals('android'));
      expect(info.sdkInt, equals(36));
      expect(info.minSdk, equals(30));
      expect(info.packageName, equals(AppConstants.androidApplicationId));
    });

    test('deviceInfo throws NativeBridgeException when plugin is missing', () async {
      await expectLater(
        service.deviceInfo(),
        throwsA(
          isA<NativeBridgeException>()
              .having((NativeBridgeException e) => e.code, 'code', 'missing_plugin')
              .having(
                (NativeBridgeException e) => e.isNotImplemented,
                'isNotImplemented',
                isTrue,
              ),
        ),
      );
    });

    test('deviceInfo propagates PlatformException as NativeBridgeException', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'native_failure', message: 'Boom');
      });

      await expectLater(
        service.deviceInfo(),
        throwsA(
          isA<NativeBridgeException>()
              .having((NativeBridgeException e) => e.code, 'code', 'native_failure')
              .having((NativeBridgeException e) => e.message, 'message', 'Boom'),
        ),
      );
    });

    test('Phase A2 accessibility and APK methods decode responses', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodIsServiceEnabled:
            return true;
          case ChannelConstants.methodIsAppInstalled:
            return true;
          case ChannelConstants.methodTapAt:
            return true;
          case ChannelConstants.methodGetScreen:
            return <String, Object?>{
              'schemaVersion': 1,
              'packageName': 'com.smoothoperator.buggyshop',
              'imeVisible': false,
              'nodes': <Map<String, Object?>>[],
            };
          case ChannelConstants.methodPerformAction:
            return <String, Object?>{
              'schemaVersion': 1,
              'ok': true,
              'error': null,
              'durationMs': 42,
              'usedFallbackGesture': false,
            };
          default:
            return null;
        }
      });

      expect(await service.isServiceEnabled(), isTrue);
      expect(await service.isAppInstalled('com.smoothoperator.buggyshop'), isTrue);
      expect(await service.tapAt(x: 100, y: 200), isTrue);

      final screen = await service.getScreen();
      expect(screen['packageName'], equals('com.smoothoperator.buggyshop'));

      final actionResult = await service.performAction(<String, Object?>{
        'actionType': 'tap',
        'nodeId': 'n_1',
      });
      expect(actionResult.ok, isTrue);
      expect(actionResult.durationMs, equals(42));
      expect(actionResult.usedFallbackGesture, isFalse);
    });

    test('Phase C screenshot and recording methods decode responses', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodCaptureScreenshot:
            return '/data/user/0/com.smoothoperator.testpilot/files/evidence/screenshots/shot_1.jpg';
          case ChannelConstants.methodCheckRecordingPermission:
            return true;
          case ChannelConstants.methodStartRecording:
            return null;
          case ChannelConstants.methodStopRecording:
            return '/data/user/0/com.smoothoperator.testpilot/files/evidence/videos/session_1.mp4';
          case ChannelConstants.methodTrimClip:
            return '/data/user/0/com.smoothoperator.testpilot/files/evidence/videos/clip_1.mp4';
          default:
            return null;
        }
      });

      expect(
        await service.captureScreenshot(),
        endsWith('shot_1.jpg'),
      );
      expect(await service.checkRecordingPermission(), isTrue);
      await service.startRecording();
      expect(
        await service.stopRecording(),
        endsWith('session_1.mp4'),
      );
      expect(
        await service.trimClip(
          videoPath: '/data/session_1.mp4',
          startMs: 1000,
          endMs: 14000,
          outputPath: '/data/clip_1.mp4',
        ),
        endsWith('clip_1.mp4'),
      );
    });

    test('model download native bridge methods pass expected args and decode status', () async {
      final called = <String>[];
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        called.add(call.method);
        switch (call.method) {
          case ChannelConstants.methodGetModelDownloadStatus:
            return <String, Object?>{
              'state': 'downloading',
              'downloadedBytes': 1024,
              'totalBytes': 2481831936,
            };
          default:
            return null;
        }
      });

      await service.startModelDownload(
        url: 'https://cdn.example.test/gemma-4-E2B-it.litertlm',
        destPath: '/storage/emulated/0/Android/data/com.smoothoperator.testpilot/files/models/gemma-4-E2B-it.litertlm',
        expectedBytes: 2481831936,
        sha256: 'abc',
        modelName: 'Gemma 4 E2B (LiteRT-LM)',
      );
      await service.pauseModelDownload();
      await service.cancelModelDownload();
      final status = await service.getModelDownloadStatus();

      expect(called, equals(<String>[
        ChannelConstants.methodStartModelDownload,
        ChannelConstants.methodPauseModelDownload,
        ChannelConstants.methodCancelModelDownload,
        ChannelConstants.methodGetModelDownloadStatus,
      ]));
      expect(status['state'], equals('downloading'));
      expect(status['downloadedBytes'], equals(1024));
    });

    test('local LiteRT-LM inference bridge methods pass args and decode responses', () async {
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodLoadLocalModel:
            return <String, Object?>{
              'loaded': true,
              'backend': 'GPU',
              'modelPath': call.arguments['modelPath'],
            };
          case ChannelConstants.methodGetLocalModelStatus:
            return <String, Object?>{
              'loaded': true,
              'backend': 'GPU',
              'modelPath': '/models/gemma-4-E2B-it.litertlm',
            };
          case ChannelConstants.methodGenerateLocalAiText:
            return <String, Object?>{
              'text': '{"objective":"Test","scenarios":[]}',
              'backend': 'GPU',
              'latencyMs': 310,
            };
          default:
            return null;
        }
      });

      final loadRes = await service.loadLocalModel('/models/gemma-4-E2B-it.litertlm');
      expect(loadRes['loaded'], isTrue);
      expect(loadRes['backend'], equals('GPU'));

      final statusRes = await service.getLocalModelStatus();
      expect(statusRes['loaded'], isTrue);

      final genRes = await service.generateLocalAiText(
        userPrompt: 'Generate test plan',
        systemPrompt: 'Respond in JSON',
      );
      expect(genRes['text'], contains('scenarios'));
      expect(genRes['backend'], equals('GPU'));

      await service.unloadLocalModel();
    });
  });
}
