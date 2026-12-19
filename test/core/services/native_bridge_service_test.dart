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

    test('Phase 1+ methods explicitly throw not_implemented', () async {
      await expectLater(
        service.isServiceEnabled(),
        throwsA(
          isA<NativeBridgeException>().having(
            (NativeBridgeException e) => e.isNotImplemented,
            'isNotImplemented',
            isTrue,
          ),
        ),
      );
      await expectLater(
        service.listInstalledApps(),
        throwsA(
          isA<NativeBridgeException>().having(
            (NativeBridgeException e) => e.isNotImplemented,
            'isNotImplemented',
            isTrue,
          ),
        ),
      );
      await expectLater(
        service.tapAt(x: 100, y: 200),
        throwsA(
          isA<NativeBridgeException>().having(
            (NativeBridgeException e) => e.isNotImplemented,
            'isNotImplemented',
            isTrue,
          ),
        ),
      );
    });
  });
}
