import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:testpilot/core/database/testpilot_database.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/features/ai_planner/controllers/ai_planner_controller.dart';
import 'package:testpilot/features/ai_planner/views/ai_test_plan_preview_screen.dart';
import 'package:testpilot/features/live_monitoring/views/live_monitoring_screen.dart';
import 'package:testpilot/features/test_execution/controllers/test_execution_controller.dart';
import 'package:testpilot/app/routes/app_routes.dart';

class _CountingController extends TestExecutionController {
  _CountingController()
    : super(nativeBridge: NativeBridgeService(), database: TestPilotDatabase());

  int starts = 0;

  @override
  Future<void> startTestSession({
    ApkMetadata? app,
    String objective = '',
    TestDepth depth = TestDepth.quick,
    List<TestCategory> categories = const <TestCategory>[],
    List<TestScenario> scenarios = const <TestScenario>[],
    String additionalInstructions = '',
  }) async {
    starts += 1;
    sessionId.value = 'sess_$starts';
  }
}

void main() {
  tearDown(Get.reset);

  testWidgets('LOGIC-005a: the plan screen starts a new run after an old one', (
    WidgetTester tester,
  ) async {
    Get.testMode = true;
    final exec = _CountingController()..sessionId.value = 'sess_old';
    Get.put<TestExecutionController>(exec, permanent: true);
    final planner = Get.put(AiPlannerController());
    planner.addCustomScenario(name: 'a', action: 'Tap', expected: 'b');

    await tester.pumpWidget(
      GetMaterialApp(
        home: const AiTestPlanPreviewScreen(),
        getPages: <GetPage<dynamic>>[
          GetPage<dynamic>(
            name: AppRoutes.liveMonitoring,
            page: () => const LiveMonitoringScreen(),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Start live session'));
    await tester.pumpAndSettle();

    expect(exec.starts, 1);
  });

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
