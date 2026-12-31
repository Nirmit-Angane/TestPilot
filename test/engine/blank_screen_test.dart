import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/engine/explorer/explorer.dart';
import 'package:testpilot/engine/oracles/oracles.dart';
import 'package:testpilot/engine/perception/perception.dart';
import 'package:testpilot/engine/session_loop.dart';

const _app = 'com.example.app';

/// One button. After it is tapped the screen is blank for [blankReads] reads.
/// With [startsBlank] the app is blank before anything was tapped.
Future<List<BugReport>> _run({
  required int blankReads,
  bool startsBlank = false,
  bool thenGone = false,
  String goneTo = 'com.android.launcher',
}) async {
  var left = startsBlank ? blankReads : 0;
  var gone = false;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel(ChannelConstants.nativeMethodChannel),
        (MethodCall call) async {
          switch (call.method) {
            case ChannelConstants.methodGetScreen:
              final blank = left > 0;
              if (blank) left -= 1;
              if (thenGone && blank && left == 0) gone = true;
              if (gone && !blank) {
                return <String, Object?>{
                  'packageName': goneTo,
                  'nodes': <Object?>[
                    <String, Object?>{
                      'nodeId': 'l_1',
                      'text': 'Home',
                      'bounds': <String, int>{'left': 0, 'top': 0, 'right': 90, 'bottom': 90},
                    },
                  ],
                };
              }
              return <String, Object?>{
                'packageName': _app,
                'nodes': <Map<String, Object?>>[
                  if (!blank)
                    <String, Object?>{
                      'nodeId': 'n_1',
                      'className': 'android.widget.Button',
                      'text': 'Open',
                      'clickable': true,
                      'bounds': <String, int>{
                        'left': 0,
                        'top': 400,
                        'right': 900,
                        'bottom': 600,
                      },
                    },
                ],
              };
            case ChannelConstants.methodLaunchApp:
              gone = false;
              return null;
            case ChannelConstants.methodPerformAction:
              left = blankReads;
              return <String, Object?>{'schemaVersion': 1, 'ok': true};
            case ChannelConstants.methodCaptureScreenshot:
              return null;
            default:
              return true;
          }
        },
      );
  final bugs = <BugReport>[];
  await SessionLoop(
    nativeBridge: NativeBridgeService(),
    stepDelay: Duration.zero,
    blankRecheckDelay: Duration.zero,
  ).run(
    sessionId: 's',
    targetPackage: _app,
    maxSteps: 3,
    callbacks: SessionLoopCallbacks(onBug: bugs.add),
  );
  return thenGone
      ? bugs
      : bugs.where((b) => b.title.startsWith('Blank screen')).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('NEW-02: a screen that stays blank after a tap is reported', () async {
    expect(await _run(blankReads: 99), hasLength(1));
  });

  test('NEW-02: a screen that is only briefly blank is not', () async {
    expect(await _run(blankReads: 1), isEmpty);
  });

  test("Android's own not-responding dialog is not a blank screen", () {
    final dialog = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': _app,
      'activityName': 'com.android.server.am.AppNotRespondingDialog',
      'nodes': <Object?>[],
    });
    final bugs = OracleRunner().evaluate(
      before: dialog,
      after: dialog,
      lastAction: const ProposedAction(
        actionType: ExplorerActionType.tap,
        reason: 'tap',
      ),
      lastResult: null,
      targetPackage: _app,
      recentSteps: const <String>[],
      reportedFingerprints: <String>{},
    );
    expect(bugs.where((b) => b.title.startsWith('Blank screen')), isEmpty);
  });

  test('NEW-02: a blank screen after Back is not', () {
    final blank = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': _app,
      'nodes': <Object?>[],
    });
    final bugs = OracleRunner().evaluate(
      before: blank,
      after: blank,
      lastAction: const ProposedAction(
        actionType: ExplorerActionType.global,
        globalActionCode: 1,
        reason: 'back',
      ),
      lastResult: null,
      targetPackage: _app,
      recentSteps: const <String>[],
      reportedFingerprints: <String>{},
    );
    expect(bugs, isEmpty);
  });

  test('a filled field is named by its hint, not by what is in it', () {
    final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': _app,
      'nodes': <Object?>[
        <String, Object?>{
          'nodeId': 'n_1',
          'className': 'android.widget.EditText',
          'text': 'aaaaaaaa',
          'hint': 'Email',
          'editable': true,
          'bounds': <String, int>{'left': 0, 'top': 0, 'right': 900, 'bottom': 90},
        },
      ],
    });
    expect(screen.elements.single.label, 'Email');
  });

  test('tapping again while the error already shows is not a dead button', () {
    List<BugReport> dead(String message) {
      final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
        'packageName': _app,
        'nodes': <Object?>[
          for (final label in <String>[message, 'Login'])
            <String, Object?>{
              'nodeId': label,
              'text': label,
              'clickable': label == 'Login',
              'bounds': <String, int>{'left': 0, 'top': 0, 'right': 900, 'bottom': 90},
            },
        ],
      });
      return OracleRunner()
          .evaluate(
            before: screen,
            after: screen,
            lastAction: ProposedAction(
              actionType: ExplorerActionType.tap,
              element: screen.elements.last,
              reason: 'tap',
            ),
            lastResult: const ActionResult(ok: true, durationMs: 1),
            targetPackage: _app,
            recentSteps: const <String>[],
            reportedFingerprints: <String>{},
          )
          .where((b) => b.title.startsWith('Unresponsive'))
          .toList();
    }

    expect(dead('Invalid credentials'), isEmpty);
    expect(dead('Welcome'), hasLength(1));
  });

  test('a crashed app is a crash, not a blank screen', () async {
    final bugs = await _run(blankReads: 3, thenGone: true);
    expect(bugs.map((b) => b.severity), contains('Critical'));
    expect(bugs.where((b) => b.title.startsWith('Blank screen')), isEmpty);
  });

  test('a crash that drops back to TestPilot is a crash', () async {
    final bugs = await _run(
      blankReads: 3,
      thenGone: true,
      goneTo: 'com.smoothoperator.testpilot',
    );
    expect(bugs.map((b) => b.title).first, startsWith('App closed unexpectedly'));
    expect(bugs.first.severity, 'Critical');
  });

  test('NEW-02: a blank screen at app start is not', () async {
    expect(await _run(blankReads: 2, startsBlank: true), isEmpty);
  });
}
