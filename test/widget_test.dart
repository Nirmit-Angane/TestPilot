import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/app/app.dart';
import 'package:testpilot/app/routes/app_routes.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/auth_service.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/core/services/public_api_service.dart';
import 'package:testpilot/core/services/settings_sync_service.dart';
import 'package:testpilot/core/services/storage_service.dart';
import 'package:testpilot/core/services/testpilot_state_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  Bindings buildTestBinding() {
    return BindingsBuilder<void>(() {
      final nativeBridge = Get.put<NativeBridgeService>(
        NativeBridgeService(),
        permanent: true,
      );
      final storageService = Get.put<StorageService>(
        StorageService(
          directoryResolver: () async => const StorageDirectories(
            documentsPath: '/data/user/0/com.smoothoperator.testpilot/files',
            supportPath: '/data/user/0/com.smoothoperator.testpilot/app_flutter',
            databasesPath: '/data/user/0/com.smoothoperator.testpilot/databases',
          ),
        ),
        permanent: true,
      );
      final stateService = Get.put<TestPilotStateService>(
        TestPilotStateService(
          nativeBridge: nativeBridge,
          storageService: storageService,
        ),
        permanent: true,
      );
      final authService = Get.put<AuthService>(
        AuthService(storageService: storageService),
        permanent: true,
      );
      Get.put<PublicApiService>(PublicApiService(), permanent: true);
      Get.put<SettingsSyncService>(
        SettingsSyncService(
          authService: authService,
          stateService: stateService,
          storageService: storageService,
        ),
        permanent: true,
      );
    });
  }

  const nativeChannel = MethodChannel(ChannelConstants.nativeMethodChannel);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    messenger.setMockMethodCallHandler(nativeChannel, (MethodCall call) async {
      if (call.method == ChannelConstants.methodListInstalledApps) {
        return <Map<String, Object?>>[];
      }
      throw MissingPluginException('Unmocked ${call.method}');
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(nativeChannel, null);
    Get.reset();
  });

  testWidgets('Onboarding advances to Welcome and Home', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildTestBinding(),
        initialRoute: AppRoutes.onboarding,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your phone tests your app'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text("Let's set up TestPilot"), findsOneWidget);
    final guestFinder = find.text('Continue without an account');
    await tester.ensureVisible(guestFinder);
    await tester.tap(guestFinder);
    await tester.pumpAndSettle();

    expect(find.text('Permissions'), findsOneWidget);
  });

  testWidgets('Home dashboard starts empty without dummy data and navigates to New test', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildTestBinding(),
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TestPilot'), findsOneWidget);
    expect(find.text('AI ready'), findsOneWidget);
    expect(find.text('Test your first app'), findsOneWidget);
    expect(find.text('No tests yet.'), findsOneWidget);
    expect(find.textContaining('BuggyShop'), findsNothing);
    expect(find.textContaining('FitPulse'), findsNothing);
    expect(find.textContaining('NoteFlow'), findsNothing);

    await tester.tap(find.text('New test'));
    await tester.pumpAndSettle();
    expect(find.text('Choose an app'), findsOneWidget);
  });

  testWidgets('Home dashboard displays real executed test results and opens report', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildTestBinding(),
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    final state = Get.find<TestPilotStateService>();
    final now = DateTime.now();
    state.upsertRunFromSession(
      TestSession(
        id: 'sess_real_1',
        app: const ApkMetadata(
          filePath: '/data/local/tmp/myshop.apk',
          fileSizeBytes: 1024,
          appName: 'MyShop',
          packageName: 'com.user.myshop',
          versionName: '2.0.1',
          versionCode: 20,
          minSdk: 30,
          isInstalled: true,
        ),
        objective: 'Test login and checkout flow',
        depth: TestDepth.quick,
        categories: const <TestCategory>[TestCategory.functional],
        environment: 'Android 15',
        status: 'completed',
        startedAt: now.subtract(const Duration(seconds: 42)),
        endedAt: now,
        scenarios: const <TestScenario>[],
        steps: const <TestStep>[
          TestStep(
            id: 's1',
            sessionId: 'sess_real_1',
            stepNumber: 1,
            action: 'Tap Login button',
            screenName: 'Login',
            status: 'passed',
            timestampSeconds: 10,
          ),
          TestStep(
            id: 's2',
            sessionId: 'sess_real_1',
            stepNumber: 2,
            action: 'Tap Checkout',
            screenName: 'Cart',
            status: 'failed',
            timestampSeconds: 30,
            detail: 'NullPointerException',
          ),
        ],
        bugs: const <BugReport>[
          BugReport(
            id: 'b1',
            title: 'Crash on Cart checkout',
            description: 'MyShop keeps stopping',
            severity: 'Critical',
            screenName: 'Cart',
            reproductionSteps: <String>['Tap Login button', 'Tap Checkout'],
            expectedResult: 'Opens payment summary',
            actualResult: 'NullPointerException in CartActivity',
            confidence: 0.95,
            verificationStatus: 'Confirmed failure',
          ),
        ],
        evidence: const <TestEvidence>[],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('MyShop 2.0.1'), findsWidgets);
    expect(find.text('Tested: Test login and checkout flow'), findsOneWidget);
    expect(find.text('1 bug'), findsNWidgets(2));
    expect(find.text('2 steps'), findsOneWidget);

    await tester.tap(find.text('MyShop 2.0.1').first);
    await tester.pumpAndSettle();

    expect(find.text('Test report'), findsOneWidget);
    expect(find.text('Crash on Cart checkout'), findsOneWidget);
  });

  testWidgets('Settings navigates to Edge states gallery', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildTestBinding(),
        initialRoute: AppRoutes.settings,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsWidgets);
    final edgeFinder = find.text('Edge & error states gallery');
    await tester.scrollUntilVisible(edgeFinder, 200);
    await tester.ensureVisible(edgeFinder);
    await tester.pumpAndSettle();
    await tester.tap(edgeFinder);
    await tester.pumpAndSettle();

    expect(find.text('Empty, error and edge states'), findsOneWidget);
  });

  testWidgets('Settings toggles between on-device and cloud-based AI mode', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildTestBinding(),
        initialRoute: AppRoutes.settings,
      ),
    );
    await tester.pumpAndSettle();

    final state = Get.find<TestPilotStateService>();
    expect(state.preferCloudAi.value, isFalse);

    final toggleFinder = find.widgetWithText(SwitchListTile, 'Use cloud-based AI');
    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();

    expect(state.preferCloudAi.value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('ai_prefer_cloud'), isTrue);
  });
}
