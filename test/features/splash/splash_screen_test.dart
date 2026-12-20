import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
import 'package:testpilot/features/splash/splash_screen.dart';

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
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  tearDown(Get.reset);

  testWidgets('App launches onto SplashScreen and displays 01._splash UI', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(TestPilotApp(initialBinding: buildTestBinding()));
    await tester.pump();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);
    expect(find.text('TestPilot'), findsOneWidget);
    expect(find.text('AI tester on your phone'), findsOneWidget);
    expect(
      find.text('Runs on-device. Your app data stays on this phone.'),
      findsOneWidget,
    );
    expect(find.text('Starting test engine'), findsOneWidget);
    expect(find.text('00%'), findsOneWidget);

    // Mid-animation status updates
    await tester.pump(const Duration(milliseconds: 2300));
    expect(find.text('Loading on-device model'), findsOneWidget);

    // Finish splash animation + minimum duration -> navigates to onboarding
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pumpAndSettle();

    expect(find.text('Your phone tests your app'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
    expect(Get.currentRoute, AppRoutes.onboarding);
  });

  testWidgets('SplashScreen reaches Ready to test and 100% when settled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: const SplashScreen(autoNavigate: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ready to test'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(
      find.bySemanticsLabel('TestPilot crash-test target logo'),
      findsOneWidget,
    );
  });

  testWidgets('SplashScreen respects reduced motion preference', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: GetMaterialApp(
          home: SplashScreen(autoNavigate: false),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Ready to test'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });
}
