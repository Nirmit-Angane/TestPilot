import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/database/testpilot_database.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/features/test_execution/controllers/test_execution_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TestExecutionController', () {
    test('LOGIC-004: a second test cannot start while one is running', () async {
      const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var starts = 0;
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodStartTestSession:
            starts += 1;
            return null;
          case ChannelConstants.methodGetScreen:
            return <String, Object?>{'nodes': <Object?>[]};
          case ChannelConstants.methodIsServiceEnabled:
            return false;
          default:
            return null;
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final controller = TestExecutionController(
        nativeBridge: NativeBridgeService(),
        database: TestPilotDatabase(),
      );

      // Both at once, then once more while the first is running.
      final first = controller.startTestSession(objective: 'one');
      await controller.startTestSession(objective: 'two');
      await first;
      final id = controller.sessionId.value;
      await controller.startTestSession(objective: 'three');

      expect(starts, equals(1));
      expect(controller.sessionId.value, equals(id));
      expect(controller.activeSession!.objective, equals('one'));
      await controller.stopTestSession();
      expect(controller.isBusy, isFalse);
      controller.onClose();
    });

    test('a test that breaks halfway stops the screen recording', () async {
      const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call.method);
        switch (call.method) {
          case ChannelConstants.methodIsServiceEnabled:
            return true;
          case ChannelConstants.methodGetScreen:
            throw PlatformException(code: 'service_off');
          default:
            return null;
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final controller = TestExecutionController(
        nativeBridge: NativeBridgeService(),
        database: TestPilotDatabase(),
      );

      await controller.startTestSession(objective: 'break');
      for (var i = 0; i < 100 && controller.isRecording.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      expect(controller.sessionStatus.value, 'Error');
      expect(calls, contains(ChannelConstants.methodStopRecording));
      expect(calls, contains(ChannelConstants.methodStopTestSession));
      controller.onClose();
    });

    test('handleNativeEvent updates live state and timeline', () {
      final controller = TestExecutionController(
        nativeBridge: NativeBridgeService(),
        database: TestPilotDatabase(),
      );

      controller.handleNativeEvent(
        const NativeEvent(
          type: 'session_started',
          timestampMs: 1000,
          sessionId: 'sess_1',
          screenName: 'Launcher',
          action: 'Test session started',
        ),
      );
      controller.handleNativeEvent(
        const NativeEvent(
          type: 'screen_changed',
          timestampMs: 2000,
          sessionId: 'sess_1',
          screenName: 'Login',
          action: 'Login screen detected',
        ),
      );
      controller.handleNativeEvent(
        const NativeEvent(
          type: 'crash_detected',
          timestampMs: 3000,
          sessionId: 'sess_1',
          screenName: 'Login',
          action: 'Login button tapped',
          message: 'NullPointerException in LoginActivity',
        ),
      );

      expect(controller.currentScreen.value, equals('Login'));
      expect(controller.completedSteps.value, equals(3));
      expect(controller.discoveredBugs.value, equals(1));
      expect(controller.timelineSteps, hasLength(3));
      expect(controller.bugs.first.severity, equals('Critical'));

      controller.onClose();
    });

    test('startTestSession reports Backend unavailable when native plugin is missing', () async {
      final controller = TestExecutionController(
        nativeBridge: NativeBridgeService(),
        database: TestPilotDatabase(),
      );

      await controller.startTestSession(objective: 'Test login');
      expect(controller.isRunning.value, isFalse);
      expect(controller.sessionStatus.value, equals('Could not start'));
      expect(controller.errorMessage.value, isNotNull);

      controller.onClose();
    });
  });
}
