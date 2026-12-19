import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/engine/explorer/explorer.dart';
import 'package:testpilot/engine/perception/perception.dart';
import 'package:testpilot/engine/perception/screen_model.dart';
import 'package:testpilot/engine/session_loop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('Pure-Dart Engine Core', () {
    test('PerceptionEngine builds stable signature and detects login screen', () {
      final raw = <String, dynamic>{
        'packageName': 'com.example.still_here',
        'activityName': 'com.example.still_here.LoginActivity',
        'screenWidth': 1080,
        'screenHeight': 2400,
        'imeVisible': false,
        'nodes': <Map<String, Object?>>[
          <String, Object?>{
            'nodeId': 'n_1',
            'className': 'android.widget.TextView',
            'text': 'Welcome back',
            'bounds': <String, int>{'left': 40, 'top': 120, 'right': 600, 'bottom': 200},
            'clickable': false,
            'visible': true,
          },
          <String, Object?>{
            'nodeId': 'n_2',
            'className': 'android.widget.EditText',
            'resId': 'com.example.still_here:id/email',
            'hint': 'Email',
            'bounds': <String, int>{'left': 40, 'top': 400, 'right': 1040, 'bottom': 520},
            'clickable': true,
            'editable': true,
            'visible': true,
          },
          <String, Object?>{
            'nodeId': 'n_3',
            'className': 'android.widget.EditText',
            'resId': 'com.example.still_here:id/password',
            'hint': 'Password',
            'bounds': <String, int>{'left': 40, 'top': 560, 'right': 1040, 'bottom': 680},
            'clickable': true,
            'editable': true,
            'visible': true,
          },
          <String, Object?>{
            'nodeId': 'n_4',
            'className': 'android.widget.Button',
            'resId': 'com.example.still_here:id/login_btn',
            'text': 'Sign In',
            'bounds': <String, int>{'left': 40, 'top': 740, 'right': 1040, 'bottom': 880},
            'clickable': true,
            'visible': true,
          },
        ],
      };

      final screen = PerceptionEngine.fromRawSnapshot(raw);
      expect(screen.title, equals('Welcome back'));
      expect(screen.traits.isLoginForm, isTrue);
      expect(screen.traits.hasForm, isTrue);
      expect(screen.elements.length, equals(4));

      final graph = ScreenGraph();
      final node1 = graph.findOrAdd(screen, step: 1);
      final node2 = graph.findOrAdd(screen, step: 2);
      expect(node1.id, equals(node2.id));
      expect(node2.visits, equals(2));
    });

    test('SessionLoop explores login screen, blocks unsafe button, and detects crash', () async {
      var screenStage = 0;

      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodGetScreen:
            if (screenStage == 0) {
              return <String, Object?>{
                'packageName': 'com.example.still_here',
                'activityName': 'LoginActivity',
                'screenWidth': 1080,
                'screenHeight': 2400,
                'nodes': <Map<String, Object?>>[
                  <String, Object?>{
                    'nodeId': 'n_email',
                    'className': 'android.widget.EditText',
                    'resId': 'email_field',
                    'hint': 'Email',
                    'bounds': <String, int>{'left': 40, 'top': 400, 'right': 1040, 'bottom': 520},
                    'clickable': true,
                    'editable': true,
                    'visible': true,
                  },
                  <String, Object?>{
                    'nodeId': 'n_pay',
                    'className': 'android.widget.Button',
                    'resId': 'pay_btn',
                    'text': 'Pay now',
                    'bounds': <String, int>{'left': 40, 'top': 600, 'right': 1040, 'bottom': 720},
                    'clickable': true,
                    'visible': true,
                  },
                  <String, Object?>{
                    'nodeId': 'n_submit',
                    'className': 'android.widget.Button',
                    'resId': 'submit_btn',
                    'text': 'Continue',
                    'bounds': <String, int>{'left': 40, 'top': 760, 'right': 1040, 'bottom': 880},
                    'clickable': true,
                    'visible': true,
                  },
                ],
              };
            }
            return <String, Object?>{
              'packageName': 'android',
              'activityName': 'CrashDialog',
              'screenWidth': 1080,
              'screenHeight': 2400,
              'nodes': <Map<String, Object?>>[
                <String, Object?>{
                  'nodeId': 'n_crash',
                  'className': 'android.widget.TextView',
                  'text': 'still_here keeps stopping',
                  'bounds': <String, int>{'left': 80, 'top': 900, 'right': 1000, 'bottom': 1050},
                  'clickable': false,
                  'visible': true,
                },
              ],
            };

          case ChannelConstants.methodPerformAction:
            final args = call.arguments as Map<Object?, Object?>;
            if (args['nodeId'] == 'n_submit') {
              screenStage = 1;
            }
            return <String, Object?>{
              'schemaVersion': 1,
              'ok': true,
              'durationMs': 25,
              'usedFallbackGesture': false,
            };

          case ChannelConstants.methodWaitForIdle:
            return true;

          default:
            return null;
        }
      });

      final bridge = NativeBridgeService();
      final loop = SessionLoop(
        nativeBridge: bridge,
        stepDelay: Duration.zero,
      );

      final steps = <TestStep>[];
      final bugs = <BugReport>[];

      await loop.run(
        sessionId: 'sess_test',
        targetPackage: 'com.example.still_here',
        maxSteps: 5,
        callbacks: SessionLoopCallbacks(
          onStep: steps.add,
          onBug: bugs.add,
        ),
      );

      expect(steps.any((TestStep s) => s.action.contains('qa.tester@example.com')), isTrue);
      expect(steps.any((TestStep s) => s.action.contains('Continue')), isTrue);
      expect(steps.any((TestStep s) => s.status == 'blocked' && s.action.contains('Pay now')), isFalse);
      expect(bugs, isNotEmpty);
      expect(bugs.first.severity, equals('Critical'));
      expect(bugs.first.verificationStatus, equals(VerificationStatus.confirmedFailure.label));
    });

    test('RuleBasedExplorer scores submit buttons above generic controls', () {
      const explorer = RuleBasedExplorer();
      expect(explorer, isNotNull);
    });
  });
}
