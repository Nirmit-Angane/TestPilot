import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/features/live_monitoring/views/live_monitoring_screen.dart';
import 'package:testpilot/features/test_execution/controllers/test_execution_controller.dart';
import 'package:testpilot/app/routes/app_routes.dart';

void main() {
  tearDown(Get.reset);

  testWidgets('LOGIC-005b: leaving the screen does not delete the run', (
    WidgetTester tester,
  ) async {
    Get.put(NativeBridgeService(), permanent: true);
    await tester.pumpWidget(
      GetMaterialApp(
        home: const SizedBox(),
        getPages: <GetPage<dynamic>>[
          GetPage<dynamic>(
            name: AppRoutes.liveMonitoring,
            page: () => const LiveMonitoringScreen(),
          ),
        ],
      ),
    );
    Get.toNamed<void>(AppRoutes.liveMonitoring);
    await tester.pumpAndSettle();
    expect(Get.isRegistered<TestExecutionController>(), isTrue);

    Get.back<void>();
    await tester.pumpAndSettle();

    expect(Get.isRegistered<TestExecutionController>(), isTrue);
  });
}
