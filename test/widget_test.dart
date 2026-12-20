import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:testpilot/app/app.dart';
import 'package:testpilot/app/routes/app_routes.dart';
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

  setUp(() {
    Get.reset();
    Get.testMode = true;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(Get.reset);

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

  testWidgets('Home dashboard renders recent tests and navigates to New test', (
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
    expect(find.text('BuggyShop 1.0.3'), findsWidgets);

    await tester.tap(find.text('New test'));
    await tester.pumpAndSettle();
    expect(find.text('Choose an app'), findsOneWidget);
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
}
