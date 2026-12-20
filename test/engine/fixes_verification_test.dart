import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/engine/explorer/explorer.dart';
import 'package:testpilot/engine/explorer/input_factory.dart';
import 'package:testpilot/engine/oracles/oracles.dart';
import 'package:testpilot/engine/perception/perception.dart';
import 'package:testpilot/engine/perception/screen_model.dart';
import 'package:testpilot/engine/safety/credential_masker.dart';
import 'package:testpilot/engine/session_loop.dart';
import 'package:testpilot/features/ai_planner/validators/safety_guard.dart';
import 'package:testpilot/features/reports/services/report_generator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('F11: SafetyGuard, Oracles, Explorer, Login Masking & Crash-Without-Dialog', () {
    test('F2: SafetyGuard blocks restricted words with whole-word matching', () {
      final guard = SafetyGuard(
        blockedKeywords: <String>[
          ...SafetyGuard.defaultBlockedKeywords,
          'premium',
        ],
      );

      expect(guard.evaluateAction("Tap 'Place order'").allowed, isFalse);
      expect(guard.evaluateAction("Tap 'Buy now'").allowed, isFalse);
      expect(guard.evaluateAction("Tap 'Logout'").allowed, isFalse);
      expect(guard.evaluateAction("Tap 'भुगतान करें'").allowed, isFalse);
      expect(guard.evaluateAction("Tap 'Go Premium'").allowed, isFalse);

      // Substrings inside normal words must be allowed
      expect(guard.evaluateAction("Tap 'Display'").allowed, isTrue);
      expect(guard.evaluateAction("Tap 'Payload'").allowed, isTrue);
      expect(guard.evaluateAction("Tap 'OK'").allowed, isTrue);
    });

    test('F3: OracleRunner detects null/NaN/500 and avoids price/PIN/name false alarms', () {
      final oracle = OracleRunner();

      ScreenSnapshot makeScreen(List<String> labels, {String title = 'Shop'}) {
        return PerceptionEngine.fromRawSnapshot(<String, dynamic>{
          'packageName': 'com.smoothoperator.buggyshop',
          'activityName': 'com.smoothoperator.buggyshop.$title',
          'screenWidth': 1080,
          'screenHeight': 2400,
          'imeVisible': false,
          'nodes': <Map<String, Object?>>[
            <String, Object?>{
              'nodeId': 'title',
              'className': 'android.widget.TextView',
              'text': title,
              'bounds': <String, int>{'left': 0, 'top': 0, 'right': 500, 'bottom': 80},
              'visible': true,
            },
            for (var i = 0; i < labels.length; i++)
              <String, Object?>{
                'nodeId': 'n_$i',
                'className': 'android.widget.TextView',
                'text': labels[i],
                'bounds': <String, int>{
                  'left': 20,
                  'top': 100 + i * 80,
                  'right': 900,
                  'bottom': 160 + i * 80,
                },
                'visible': true,
              },
          ],
        });
      }

      // Clean labels -> 0 bugs
      final cleanBugs = oracle.evaluate(
        before: null,
        after: makeScreen(<String>[
          'Price ₹1,500',
          'PIN 560404',
          'Nan Sharma',
          'Unable to find your location',
        ]),
        lastAction: null,
        lastResult: null,
        targetPackage: 'com.smoothoperator.buggyshop',
        recentSteps: const <String>[],
        reportedFingerprints: <String>{},
      );
      expect(cleanBugs, isEmpty);

      // City: null -> Medium bug
      final nullBugs = oracle.evaluate(
        before: null,
        after: makeScreen(<String>['City: null'], title: 'Profile'),
        lastAction: null,
        lastResult: null,
        targetPackage: 'com.smoothoperator.buggyshop',
        recentSteps: const <String>[],
        reportedFingerprints: <String>{},
      );
      expect(nullBugs, hasLength(1));
      expect(nullBugs.first.severity, equals('Medium'));

      // Total: NaN -> Medium bug
      final nanBugs = oracle.evaluate(
        before: null,
        after: makeScreen(<String>['Total: NaN'], title: 'Cart'),
        lastAction: null,
        lastResult: null,
        targetPackage: 'com.smoothoperator.buggyshop',
        recentSteps: const <String>[],
        reportedFingerprints: <String>{},
      );
      expect(nanBugs, hasLength(1));
      expect(nanBugs.first.severity, equals('Medium'));

      // Error 500 -> High bug
      final http500Bugs = oracle.evaluate(
        before: null,
        after: makeScreen(<String>['Error 500'], title: 'Orders'),
        lastAction: null,
        lastResult: null,
        targetPackage: 'com.smoothoperator.buggyshop',
        recentSteps: const <String>[],
        reportedFingerprints: <String>{},
      );
      expect(http500Bugs, hasLength(1));
      expect(http500Bugs.first.severity, equals('High'));
    });

    test('F7: Dialog handler uses whole-word matching and skips disabled buttons', () {
      const explorer = RuleBasedExplorer();
      final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
        'packageName': 'com.android.permissioncontroller',
        'activityName': 'GrantPermissionsActivity',
        'screenWidth': 1080,
        'screenHeight': 2400,
        'imeVisible': false,
        'nodes': <Map<String, Object?>>[
          <String, Object?>{
            'nodeId': 'b_book',
            'className': 'android.widget.Button',
            'text': 'Book',
            'bounds': <String, int>{'left': 20, 'top': 200, 'right': 300, 'bottom': 320},
            'clickable': true,
            'enabled': true,
            'visible': true,
          },
          <String, Object?>{
            'nodeId': 'b_disallow',
            'className': 'android.widget.Button',
            'text': 'Disallow',
            'bounds': <String, int>{'left': 20, 'top': 340, 'right': 300, 'bottom': 460},
            'clickable': true,
            'enabled': true,
            'visible': true,
          },
          <String, Object?>{
            'nodeId': 'b_ok_disabled',
            'className': 'android.widget.Button',
            'text': 'OK',
            'bounds': <String, int>{'left': 20, 'top': 480, 'right': 300, 'bottom': 600},
            'clickable': true,
            'enabled': false,
            'visible': true,
          },
          <String, Object?>{
            'nodeId': 'b_allow',
            'className': 'android.widget.Button',
            'text': 'Allow',
            'bounds': <String, int>{'left': 20, 'top': 620, 'right': 300, 'bottom': 740},
            'clickable': true,
            'enabled': true,
            'visible': true,
          },
        ],
      });

      final action = explorer.decideNext(
        screen: screen,
        graph: ScreenGraph(),
        targetPackage: 'com.smoothoperator.buggyshop',
      );
      expect(action.actionType, equals(ExplorerActionType.tap));
      expect(action.element?.nodeId, equals('b_allow'));
    });

    test('F1 + F4: SessionLoop uses real test account, masks password in report, and reports crash without dialog', () async {
      const secretPass = 'SuperSecret99!';
      var stepCall = 0;
      final launchedPackages = <String>[];
      final typedTexts = <String>[];

      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case ChannelConstants.methodGetScreen:
            stepCall += 1;
            if (stepCall == 1) {
              return <String, Object?>{
                'packageName': 'com.smoothoperator.buggyshop',
                'activityName': 'LoginActivity',
                'screenWidth': 1080,
                'screenHeight': 2400,
                'imeVisible': false,
                'nodes': <Map<String, Object?>>[
                  <String, Object?>{
                    'nodeId': 'n_email',
                    'className': 'android.widget.EditText',
                    'hint': 'Email',
                    'bounds': <String, int>{'left': 40, 'top': 200, 'right': 1000, 'bottom': 340},
                    'clickable': true,
                    'editable': true,
                    'enabled': true,
                    'visible': true,
                  },
                  <String, Object?>{
                    'nodeId': 'n_pass',
                    'className': 'android.widget.EditText',
                    'hint': 'Password',
                    'bounds': <String, int>{'left': 40, 'top': 380, 'right': 1000, 'bottom': 520},
                    'clickable': true,
                    'editable': true,
                    'enabled': true,
                    'visible': true,
                  },
                ],
              };
            }
            if (stepCall == 2) {
              return <String, Object?>{
                'packageName': 'com.smoothoperator.buggyshop',
                'activityName': 'LoginActivity',
                'screenWidth': 1080,
                'screenHeight': 2400,
                'imeVisible': false,
                'nodes': <Map<String, Object?>>[
                  <String, Object?>{
                    'nodeId': 'n_pass',
                    'className': 'android.widget.EditText',
                    'hint': 'Password',
                    'bounds': <String, int>{'left': 40, 'top': 380, 'right': 1000, 'bottom': 520},
                    'clickable': true,
                    'editable': true,
                    'enabled': true,
                    'visible': true,
                  },
                ],
              };
            }
            if (stepCall == 3) {
              // Target app crashed silently to launcher without a dialog!
              return <String, Object?>{
                'packageName': 'com.google.android.apps.nexuslauncher',
                'activityName': 'NexusLauncherActivity',
                'screenWidth': 1080,
                'screenHeight': 2400,
                'imeVisible': false,
                'nodes': <Map<String, Object?>>[],
              };
            }
            return <String, Object?>{
              'packageName': 'com.smoothoperator.buggyshop',
              'activityName': 'HomeActivity',
              'screenWidth': 1080,
              'screenHeight': 2400,
              'imeVisible': false,
              'nodes': <Map<String, Object?>>[],
            };
          case ChannelConstants.methodPerformAction:
            final args = call.arguments as Map<Object?, Object?>;
            if (args['actionType'] == 'type') {
              typedTexts.add(args['text']?.toString() ?? '');
            }
            return <String, Object?>{
              'schemaVersion': 1,
              'ok': true,
              'durationMs': 15,
            };
          case ChannelConstants.methodLaunchApp:
            final args = call.arguments as Map<Object?, Object?>;
            launchedPackages.add(args['packageName']?.toString() ?? '');
            return null;
          default:
            return null;
        }
      });

      final steps = <TestStep>[];
      final bugs = <BugReport>[];
      final loop = SessionLoop(
        nativeBridge: NativeBridgeService(),
        stepDelay: Duration.zero,
      );

      await loop.run(
        sessionId: 'sess_f1_f4',
        targetPackage: 'com.smoothoperator.buggyshop',
        maxSteps: 4,
        inputFactory: const InputFactory(
          testEmail: 'test@buggyshop.in',
          testPassword: secretPass,
          includeWrongLogin: false,
        ),
        masker: const CredentialMasker(secrets: <String>[secretPass]),
        callbacks: SessionLoopCallbacks(
          onStep: steps.add,
          onBug: bugs.add,
        ),
      );

      expect(typedTexts, contains('test@buggyshop.in'));
      expect(typedTexts, contains(secretPass));
      expect(launchedPackages, contains('com.smoothoperator.buggyshop'));

      expect(
        bugs.any(
          (BugReport b) =>
              b.severity == 'Critical' &&
              b.title.contains('App closed unexpectedly'),
        ),
        isTrue,
      );

      // Export Markdown report and verify password never appears anywhere.
      final session = TestSession(
        id: 'sess_f1_f4',
        app: const ApkMetadata(
          filePath: '',
          fileSizeBytes: 0,
          appName: 'BuggyShop',
          packageName: 'com.smoothoperator.buggyshop',
          versionName: '1.0.3',
          versionCode: 3,
          minSdk: 30,
          isInstalled: true,
        ),
        objective: 'Login check',
        depth: TestDepth.quick,
        categories: const <TestCategory>[TestCategory.functional],
        environment: 'Android 15',
        status: 'completed',
        startedAt: DateTime.now(),
        scenarios: const <TestScenario>[],
        steps: steps,
        bugs: bugs,
        evidence: const <TestEvidence>[],
      );
      final markdown = ReportGenerator.generateMarkdown(session);
      expect(markdown, isNot(contains(secretPass)));
      for (final s in steps) {
        expect(s.action, isNot(contains(secretPass)));
        expect(s.detail, isNot(contains(secretPass)));
      }
    });
  });
}
