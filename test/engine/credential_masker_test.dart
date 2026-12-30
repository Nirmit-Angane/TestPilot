import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/constants/channel_constants.dart';
import 'package:testpilot/core/database/testpilot_database.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/core/services/storage_service.dart';
import 'package:testpilot/engine/explorer/input_factory.dart';
import 'package:testpilot/engine/safety/credential_masker.dart';
import 'package:testpilot/engine/session_loop.dart';
import 'package:testpilot/features/reports/services/report_generator.dart';
import 'package:testpilot/core/services/testpilot_state_service.dart';
import 'package:testpilot/shared/models/app_models.dart';
import 'package:testpilot/features/test_execution/controllers/test_execution_controller.dart';
import 'package:get/get.dart';

import 'fake_buggyshop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('UI-108: a username is hidden only as a whole value', () {
    const masker = CredentialMasker(identities: <String>['test']);
    expect(masker.mask('Type "test" into "User"'), 'Type "••••••" into "User"');
    expect(masker.mask('Signed in as test.'), 'Signed in as ••••••.');
    for (final normal in <String>[
      'testing the latest contest',
      'test@buggyshop.in',
      'qa.test',
      'my_test',
      'Test session started',
    ]) {
      expect(masker.mask(normal), normal);
    }
  });

  test('UI-108: no step or bug shows the test account', () async {
    FakeBuggyShop().install();
    final out = <String>[];
    await SessionLoop(
      nativeBridge: NativeBridgeService(),
      stepDelay: Duration.zero,
    ).run(
      sessionId: 's',
      targetPackage: FakeBuggyShop.package,
      maxSteps: 60,
      inputFactory: const InputFactory(
        testEmail: 'test@buggyshop.in',
        testPassword: 'Buggy1234',
      ),
      masker: const CredentialMasker(
        secrets: <String>['Buggy1234'],
        identities: <String>['test@buggyshop.in'],
      ),
      callbacks: SessionLoopCallbacks(
        onStep: (s) => out.add('${s.action} ${s.screenName} ${s.detail}'),
        onBug: (b) => out.add(
          '${b.title} ${b.description} ${b.actualResult} ${b.reproductionSteps}',
        ),
      ),
    );
    expect(out.join(), contains('Type "••••••" into "Email"'));
    expect(out.join(), isNot(contains('test@buggyshop.in')));
    expect(out.join(), isNot(contains('Buggy1234')));
  });

  test('UI-108: the saved session and report hide the test account', () async {
    // Earlier tests left a fake phone on the channel; remove it.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(ChannelConstants.nativeMethodChannel),
          null,
        );
    Get.reset();
    final state = Get.put(
      TestPilotStateService(
        nativeBridge: NativeBridgeService(),
        storageService: StorageService(),
      ),
    );
    state.testAccount.value = const TestAccountConfig(
      emailOrUsername: 'test@buggyshop.in',
      password: 'Buggy1234',
    );
    // No native plugin here, so the session is saved at once as failed.
    final controller = TestExecutionController(
      nativeBridge: NativeBridgeService(),
      database: TestPilotDatabase(),
    );

    await controller.startTestSession(
      objective: 'Log in as test@buggyshop.in / Buggy1234',
    );

    final report = ReportGenerator.generateMarkdown(controller.activeSession!);
    expect(report, contains('Log in as ••••••'));
    expect(report, isNot(contains('test@buggyshop.in')));
    expect(report, isNot(contains('Buggy1234')));
    controller.onClose();
    Get.reset();
  });
}
