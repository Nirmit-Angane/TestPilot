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

  testWidgets(
    'Onboarding slides 1, 2, 3 match Stitch design and complete to Welcome',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        TestPilotApp(
          initialBinding: buildTestBinding(),
          initialRoute: AppRoutes.onboarding,
        ),
      );
      await tester.pumpAndSettle();

      // Slide 1: 02._onboarding_slide_1
      expect(find.text('01 / 03'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('BuggyShop'), findsOneWidget);
      expect(find.text('Shop'), findsOneWidget);
      expect(find.text('Canvas bag'), findsOneWidget);
      expect(find.text('Your phone tests your app'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Slide 2: 03._onboarding_slide_2
      expect(find.text('02 / 03'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('CRITICAL'), findsOneWidget);
      expect(find.text('STEP 023'), findsOneWidget);
      expect(
        find.text('Crash on a 70-letter name in Create account'),
        findsOneWidget,
      );
      expect(find.text('bug_23_crash.mp4'), findsOneWidget);
      expect(find.text('Video clip'), findsOneWidget);
      expect(find.text('Steps to reproduce'), findsOneWidget);
      expect(find.text('Crash log'), findsOneWidget);
      expect(find.text('Device details'), findsOneWidget);
      expect(find.text('Bugs come with proof'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Slide 3: 04._onboarding_slide_3 (no Skip button)
      expect(find.text('03 / 03'), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('AIR-GAPPED · 0 B SENT'), findsOneWidget);
      expect(find.text('OFFLINE'), findsOneWidget);
      expect(find.text('On-device AI active'), findsOneWidget);
      expect(find.text('Stays on phone'), findsOneWidget);
      expect(find.text('Recordings'), findsOneWidget);
      expect(find.text('Test accounts'), findsOneWidget);
      expect(find.text('Logs'), findsOneWidget);
      expect(find.text('Private and offline'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(find.text("Let's set up TestPilot"), findsOneWidget);
    },
  );

  testWidgets('Onboarding renders cleanly on compact 360x640 phone screen', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      TestPilotApp(
        initialBinding: buildTestBinding(),
        initialRoute: AppRoutes.onboarding,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your phone tests your app'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Bugs come with proof'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Private and offline'), findsOneWidget);
  });
}
