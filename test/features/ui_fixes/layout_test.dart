import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/shared/models/app_models.dart';
import 'package:testpilot/features/test_creation/new_test_setup_screen.dart';
import 'package:testpilot/features/test_creation/choose_app_screen.dart';
import 'package:testpilot/features/test_creation/test_account_screen.dart';
import 'package:testpilot/features/video_replay/video_clip_player_screen.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/database/testpilot_database.dart';
import 'package:testpilot/features/live_monitoring/views/live_monitoring_screen.dart';
import 'package:testpilot/features/test_execution/controllers/test_execution_controller.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/core/services/storage_service.dart';
import 'package:testpilot/core/services/testpilot_state_service.dart';
import 'package:testpilot/features/bug_management/bug_detail_screen.dart';
import 'package:testpilot/features/ai_setup/ai_model_setup_screen.dart';
import 'package:testpilot/features/ai_setup/services/model_manager_service.dart';
import 'package:testpilot/features/history/history_screen.dart';
import 'package:testpilot/features/home/views/home_view.dart';
import 'package:testpilot/features/reports/services/report_generator.dart';
import 'package:testpilot/features/test_creation/test_creation_sheets.dart';
import 'package:testpilot/features/test_results/test_report_screen.dart';
import 'package:testpilot/core/theme/app_colors.dart';
import 'package:testpilot/core/theme/app_theme.dart';
import 'package:testpilot/shared/widgets/tp_badges.dart';
import 'package:testpilot/shared/widgets/tp_buttons.dart';
import 'package:testpilot/shared/widgets/tp_snack.dart';

/// 320 dp wide, text scale 2.0: the worst case the audit used.
void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

Widget _app(Widget home) => GetMaterialApp(theme: AppTheme.dark, home: home);

TestExecutionController _liveRun() {
  final exec = Get.put(
    TestExecutionController(
      nativeBridge: Get.put(NativeBridgeService()),
      database: TestPilotDatabase(),
    ),
    permanent: true,
  );
  exec
    ..targetAppName.value = 'BuggyShop Deluxe'
    ..sessionStatus.value = TestExecutionController.otpStatus
    ..currentScreen.value = 'com.example.buggyshop.CreateAccountActivity'
    ..isRunning.value = true
    ..isPaused.value = true
    ..errorCode.value = 'accessibility_disabled'
    ..errorMessage.value = 'x';
  return exec;
}

/// A state with one finished run of a long-named app.
TestPilotStateService _stateWithRun(
  String status, {
  bool bug = false,
  String objective = 'Test signup and form validation',
}) {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final state = Get.put(
    TestPilotStateService(
      nativeBridge: Get.put(NativeBridgeService()),
      storageService: StorageService(),
    ),
  );
  state.upsertRunFromSession(
    TestSession(
      id: 's1',
      app: const ApkMetadata(
        filePath: '',
        fileSizeBytes: 0,
        appName: 'BuggyShop Deluxe',
        packageName: 'com.example.buggyshop',
        versionName: '1.0.3',
        versionCode: 3,
        minSdk: 30,
        isInstalled: true,
      ),
      objective: objective,
      depth: TestDepth.quick,
      categories: const <TestCategory>[],
      environment: '',
      status: status,
      startedAt: DateTime.now(),
      scenarios: const <TestScenario>[],
      steps: const <TestStep>[
        TestStep(
          id: '1',
          sessionId: 's1',
          stepNumber: 10,
          action: 'android.widget.FrameLayout screen detected',
          screenName: 'com.example.buggyshop.CreateAccountConfirmationActivity',
          timestampSeconds: 25,
          status: 'passed',
        ),
      ],
      bugs: <BugReport>[
        if (bug)
          const BugReport(
            id: 'b1',
            title: 'App crash on the Create account screen',
            description: 'BuggyShop keeps stopping',
            severity: 'Critical',
            screenName: 'com.example.buggyshop.CreateAccountActivity',
            reproductionSteps: <String>['Tap "Create account"'],
            expectedResult: 'The app stays open.',
            actualResult: '',
            confidence: 1,
            verificationStatus: 'Confirmed failure',
          ),
      ],
      evidence: const <TestEvidence>[],
    ),
  );
  return state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(ChannelConstants.nativeMethodChannel),
          (MethodCall call) async => null,
        );
  });
  tearDown(Get.reset);

  testWidgets('UI-102: button text wraps to a second line', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Column(
            children: <Widget>[
              TpPrimaryButton(label: 'Create account', onPressed: () {}),
              TpSecondaryButton(
                label: 'Continue in rules-only mode',
                icon: Icons.upload_file,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final label = tester.widget<Text>(find.text('Continue in rules-only mode'));
    expect(label.maxLines, 2);
    expect(tester.getSize(find.byType(OutlinedButton)).height, greaterThan(56));
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI-021: a selected chip is yellow with dark text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FilterChip(
            label: const Text('Has critical bugs'),
            selected: true,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    final context = tester.element(find.text('Has critical bugs'));
    expect(DefaultTextStyle.of(context).style.color, AppColors.textOnYellow);
    final ink = tester.widget<Ink>(
      find.descendant(of: find.byType(FilterChip), matching: find.byType(Ink)),
    );
    expect((ink.decoration! as ShapeDecoration).color, AppColors.yellow500);
  });

  for (final (name, screen) in <(String, Widget)>[
    ('Home', const HomeView()),
    ('History', const HistoryScreen()),
  ]) {
    testWidgets('UI-105: $name fits 320 dp at text scale 2.0', (tester) async {
      _smallPhone(tester);
      // 'Not started' is the longest result badge.
      _stateWithRun('not_run').hasActiveTest.value = false;
      await tester.pumpWidget(_app(screen));
      await tester.pumpAndSettle();
      // Scroll so that lazy list items are laid out too.
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('UI-035: AI setup fits 320 dp at text scale 2.0', (
    tester,
  ) async {
    _smallPhone(tester);
    _stateWithRun('completed');
    Get.put(ModelManagerService(nativeBridge: Get.find<NativeBridgeService>()));
    await tester.pumpWidget(_app(const AiModelSetupScreen()));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI-103: export sheet fits 320 dp at text scale 2.0', (
    tester,
  ) async {
    _smallPhone(tester);
    tester.view.padding = const FakeViewPadding(top: 48);
    _stateWithRun('completed').selectedRunId.value = 's1';
    await tester.pumpWidget(_app(const TestReportScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    // Under the status bar is 48 dp; the sheet must start below it.
    expect(
      tester.getTopLeft(find.byType(BottomSheet)).dy,
      greaterThanOrEqualTo(48),
    );
    await tester.scrollUntilVisible(
      find.text('Save .md'),
      200,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('NEW-07: step cards fit and show short screen names', (
    tester,
  ) async {
    _smallPhone(tester);
    _stateWithRun('completed').selectedRunId.value = 's1';
    await tester.pumpWidget(_app(const TestReportScreen()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Steps (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Steps (1)'));
    await tester.pumpAndSettle();
    expect(
      find.text('Step 10 • Create Account Confirmation screen'),
      findsOneWidget,
    );
    expect(find.text('Screen opened'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('UI-109: report and app agree on the counts; no 0 B line', () {
    final state = _stateWithRun('completed');
    final session = state.sessionForRun('s1')!;
    final run = state.testRuns.single;
    final report = ReportGenerator.generateMarkdown(session);
    expect(report, contains('| Bugs | ${run.bugCount} (0 confirmed, 0 not'));
    expect(report, contains('| Screens Visited | ${run.screensFound} |'));
    expect(report, isNot(contains('APK Size')));
    expect(report, isNot(contains('Suspected')));
  });

  testWidgets('UI-102: the ready sheet scrolls to its button', (tester) async {
    _smallPhone(tester);
    _stateWithRun('completed');
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showReadyToStartSheet(context),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Turn on Accessibility'),
      200,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI-101: messages are solid and at the bottom', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(_app(const Scaffold()));
    tpSnack('Saved', 'Saved as testpilot-report.md inside TestPilot.');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final bar = tester.widget<GetSnackBar>(find.byType(GetSnackBar));
    expect(bar.barBlur, 0);
    expect(bar.backgroundColor, AppColors.surface3);
    expect(bar.snackPosition, SnackPosition.BOTTOM);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  for (final scale in <double>[1.3, 2]) {
    testWidgets('UI-102: Live monitoring fits 320 dp at scale $scale', (
      tester,
    ) async {
      _smallPhone(tester);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      _stateWithRun('completed');
      _liveRun();
      await tester.pumpWidget(_app(const LiveMonitoringScreen()));
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pump(const Duration(seconds: 1));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('UI-053: Home lines up and Import APK is whole', (tester) async {
    _smallPhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    _stateWithRun('completed');
    await tester.pumpWidget(_app(const HomeView()));
    await tester.pumpAndSettle();
    final badge = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(TpStatusBadge),
    );
    expect(tester.getTopRight(badge).dx, 300);
    final label = tester.renderObject<RenderParagraph>(find.text('Import APK'));
    expect(label.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI-109: the report numbers start at the page margin', (
    tester,
  ) async {
    _stateWithRun('completed').selectedRunId.value = 's1';
    await tester.pumpWidget(_app(const TestReportScreen()));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('0 bugs')).dx, 20);
  });

  testWidgets('UI-062: an arrow shows that the report tabs scroll', (
    tester,
  ) async {
    _smallPhone(tester);
    _stateWithRun('completed').selectedRunId.value = 's1';
    await tester.pumpWidget(_app(const TestReportScreen()));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.drag(find.byType(TabBar), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI-125: bug detail shows only what was recorded', (
    tester,
  ) async {
    _stateWithRun('completed', bug: true).selectedRunId.value = 's1';
    await tester.pumpWidget(_app(const BugDetailScreen()));
    await tester.pumpAndSettle();
    final texts = tester
        .widgetList<Text>(find.byType(Text, skipOffstage: false))
        .map((t) => t.data ?? '')
        .join('|');
    for (final fake in <String>[
      'Form filled',
      'What TestPilot thinks',
      'Free memory',
      'Android Device',
      'Actual|',
    ]) {
      expect(texts, isNot(contains(fake)));
    }
  });

  for (final scale in <double>[1.3, 2]) {
    testWidgets('UI-102: bug detail fits 320 dp at scale $scale', (
      tester,
    ) async {
      _smallPhone(tester);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      _stateWithRun('completed', bug: true).selectedRunId.value = 's1';
      await tester.pumpWidget(_app(const BugDetailScreen()));
      await tester.pumpAndSettle();
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      for (final label in <String>['Open', 'Fixed', 'Not a bug']) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(
          text.size.width,
          greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity) - 1),
          reason: '$label is cut',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('UI-019: a missing clip says there is no video', (tester) async {
    await tester.pumpWidget(_app(const Scaffold()));
    Get.to<void>(
      () => const VideoClipPlayerScreen(),
      arguments: '/no/such/clip_b1.mp4',
    );
    await tester.pumpAndSettle();
    expect(find.text('No video for this bug'), findsOneWidget);
  });

  test('UI-126: an explore run is not labelled Goal', () {
    final state = _stateWithRun('completed', objective: 'Autonomous exploration');
    expect(state.testRuns.single.modeLabel, 'Explore');
  });

  testWidgets('UI-061: Remove account only when one is saved', (tester) async {
    _stateWithRun('completed');
    await tester.pumpWidget(_app(const TestAccountScreen()));
    expect(find.text('Remove account'), findsNothing);
  });

  testWidgets('UI-043: the keyboard does not cover Save account', (
    tester,
  ) async {
    _smallPhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    _stateWithRun('completed');
    await tester.pumpWidget(_app(const TestAccountScreen()));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(FilledButton)).dy,
      lessThanOrEqualTo(340),
    );
    expect(tester.takeException(), isNull);
  });

  const longApp = TargetApp(
    id: 'com.example.buggyshop.deluxe.staging',
    name: 'BuggyShop Deluxe',
    packageName: 'com.example.buggyshop.deluxe.staging',
    version: '10.20.30',
    isDebug: true,
    lastTestedLabel: 'Yesterday 23:59',
  );

  for (final scale in <double>[1.3, 2]) {
    for (final (name, screen) in <(String, Widget)>[
      ('Choose app', const ChooseAppScreen()),
      ('New test', const NewTestSetupScreen()),
    ]) {
      testWidgets('UI-116: $name fits 320 dp at scale $scale', (tester) async {
        _smallPhone(tester);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        final state = _stateWithRun('completed');
        state.selectedApp.value = longApp;
        await tester.pumpWidget(_app(screen));
        await tester.pump(const Duration(seconds: 1));
        state.installedApps.assignAll(<TargetApp>[longApp]);
        await tester.pump(const Duration(seconds: 1));
        final package = tester.widget<Text>(
          find.text(longApp.packageName).first,
        );
        expect(package.maxLines, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
