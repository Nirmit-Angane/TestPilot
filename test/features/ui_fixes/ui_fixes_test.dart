import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/app/routes/app_routes.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/database/testpilot_database.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/core/services/storage_service.dart';
import 'package:testpilot/core/services/testpilot_state_service.dart';
import 'package:testpilot/features/apk_manager/controllers/apk_manager_controller.dart';
import 'package:testpilot/features/apk_manager/services/apk_service.dart';
import 'package:testpilot/features/apk_manager/views/apk_details_screen.dart';
import 'package:testpilot/features/home/views/home_view.dart';
import 'package:testpilot/features/live_monitoring/views/live_monitoring_screen.dart';
import 'package:testpilot/features/settings/settings_screen.dart';
import 'package:testpilot/features/test_creation/new_test_setup_screen.dart';
import 'package:testpilot/features/test_execution/controllers/test_execution_controller.dart';
import 'package:testpilot/shared/models/app_models.dart';

const _app = TargetApp(
  id: 'com.example.shop',
  name: 'Shop',
  packageName: 'com.example.shop',
  version: '1.0',
);

TestPilotStateService _putState({TestPilotDatabase? database}) {
  final bridge = Get.put(NativeBridgeService(), permanent: true);
  return Get.put(
    TestPilotStateService(
      nativeBridge: bridge,
      storageService: StorageService(),
      database: database,
    ),
    permanent: true,
  );
}

class _RecordingDb extends TestPilotDatabase {
  int saves = 0;

  @override
  Future<void> saveSession(TestSession session) async => saves += 1;

  @override
  Future<void> deleteAllSessions() async {}
}

const _apk = ApkMetadata(
  filePath: '',
  fileSizeBytes: 0,
  appName: 'Shop',
  packageName: 'com.example.shop',
  versionName: '1.0',
  versionCode: 1,
  minSdk: 30,
  isInstalled: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  const channel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // What the fake phone answers; each test may change it.
  late Map<String, Object?> phone;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    phone = <String, Object?>{ChannelConstants.methodIsServiceEnabled: false};
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      return phone[call.method];
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    Get.reset();
  });

  testWidgets('D: Start stays off until the app is confirmed, per app', (
    WidgetTester tester,
  ) async {
    final state = _putState()..selectedApp.value = _app;
    state.followGoalMode.value = false;
    await tester.pumpWidget(const GetMaterialApp(home: NewTestSetupScreen()));
    await tester.pumpAndSettle();

    FilledButton start() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Start test'),
    );
    expect(start().onPressed, isNull);

    await tester.tap(find.text('I own this app or may test it'));
    await tester.pumpAndSettle();
    expect(start().onPressed, isNotNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('authorized_apps'), <String>[_app.packageName]);

    state.selectedApp.value = const TargetApp(
      id: 'com.other',
      name: 'Other',
      packageName: 'com.other',
      version: '1',
    );
    await tester.pumpAndSettle();
    expect(start().onPressed, isNull);
  });

  test('B: a demo result is never saved or listed', () async {
    final state = _putState();
    final db = _RecordingDb();
    final exec = TestExecutionController(
      nativeBridge: Get.find<NativeBridgeService>(),
      database: db,
    );

    await exec.startDemoSession(
      app: _apk,
      objective: 'x',
      depth: TestDepth.quick,
      categories: const <TestCategory>[],
      scenarios: const <TestScenario>[],
    );

    expect(exec.bugs, isNotEmpty);
    expect(db.saves, 0);
    expect(state.testRuns, isEmpty);
    exec.onClose();
  });

  test('UI-009: a test that never ran is not shown as passed', () async {
    final state = _putState();
    final db = _RecordingDb();
    // The phone refuses to start the test.
    final exec = TestExecutionController(
      nativeBridge: Get.find<NativeBridgeService>(),
      database: db,
    );
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == ChannelConstants.methodStartTestSession) {
        throw PlatformException(code: 'accessibility_disabled');
      }
      return call.method == ChannelConstants.methodIsServiceEnabled
          ? false
          : null;
    });
    await exec.startTestSession(app: _apk);
    expect(exec.errorCode.value, 'accessibility_disabled');
    expect(db.saves, 0);
    expect(state.testRuns, isEmpty);

    // A run saved with no actions reads 'Not started'.
    state.upsertRunFromSession(
      TestSession(
        id: 's1',
        app: _apk,
        objective: '',
        depth: TestDepth.quick,
        categories: const <TestCategory>[],
        environment: '',
        status: 'not_run',
        startedAt: DateTime.now(),
        scenarios: const <TestScenario>[],
        steps: const <TestStep>[],
        bugs: const <BugReport>[],
        evidence: const <TestEvidence>[],
      ),
    );
    expect(state.testRuns.single.resultLabel, 'Not started');
    expect(state.testRuns.single.passed, isFalse);
    exec.onClose();
  });

  testWidgets('UI-002: Home Open goes to the real run, Stop asks first', (
    WidgetTester tester,
  ) async {
    final state = _putState();
    final exec = TestExecutionController(
      nativeBridge: Get.find<NativeBridgeService>(),
      database: _RecordingDb(),
    )..isRunning.value = true;
    Get.put(exec, permanent: true);
    state.hasActiveTest.value = true;

    await tester.pumpWidget(
      GetMaterialApp(
        home: const HomeView(),
        getPages: <GetPage<dynamic>>[
          GetPage<dynamic>(
            name: AppRoutes.liveMonitoring,
            page: () => const LiveMonitoringScreen(),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Live monitoring'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(find.text('Stop the test?'), findsOneWidget);
    expect(exec.isRunning.value, isTrue);
    await tester.tap(find.text('Keep testing'));
    await tester.pumpAndSettle();
    expect(exec.isRunning.value, isTrue);
  });

  testWidgets('APK import leads to New test only for an installed app', (
    WidgetTester tester,
  ) async {
    final state = _putState();
    final apks = Get.put(
      ApkManagerController(
        apkService: ApkService(nativeBridge: Get.find<NativeBridgeService>()),
      ),
    );
    apks.selectedApk.value = const ApkMetadata(
      filePath: '/tmp/shop.apk',
      fileSizeBytes: 1,
      appName: 'Shop',
      packageName: 'com.example.shop',
      versionName: '1.0',
      versionCode: 1,
      minSdk: 30,
      isInstalled: false,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        home: const ApkDetailsScreen(),
        getPages: <GetPage<dynamic>>[
          GetPage<dynamic>(
            name: AppRoutes.newTest,
            page: () => const NewTestSetupScreen(),
          ),
        ],
      ),
    );
    FilledButton next() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Continue'),
    );
    expect(next().onPressed, isNull);

    apks.selectedApk.value = _apk;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('New test'), findsOneWidget);
    expect(state.selectedApp.value.packageName, 'com.example.shop');
  });

  testWidgets('UI-003: deleting all data asks first', (
    WidgetTester tester,
  ) async {
    final state = _putState(database: _RecordingDb());
    state.upsertRunFromSession(
      TestSession(
        id: 's1',
        app: _apk,
        objective: '',
        depth: TestDepth.quick,
        categories: const <TestCategory>[],
        environment: '',
        status: 'completed',
        startedAt: DateTime.now(),
        scenarios: const <TestScenario>[],
        steps: const <TestStep>[],
        bugs: const <BugReport>[],
        evidence: const <TestEvidence>[],
      ),
    );
    await tester.pumpWidget(const GetMaterialApp(home: SettingsScreen()));
    final row = find.text('Delete all local test data');
    await tester.scrollUntilVisible(row, 200);
    await tester.pumpAndSettle();

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(state.testRuns, hasLength(1));

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(state.testRuns, isEmpty);
    // Let the snackbar close.
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  test('UI-003: a failed delete is not reported as deleted', () async {
    // The host has no sqflite, so the real database fails.
    expect(await _putState().clearHistory(), isFalse);
  });
}
