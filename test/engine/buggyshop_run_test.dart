import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/engine/explorer/input_factory.dart';
import 'package:testpilot/engine/session_loop.dart';

import 'fake_buggyshop.dart';

Future<List<TestStep>> _run(
  FakeBuggyShop shop,
  InputFactory inputs, {
  int maxSteps = 150,
}) async {
  shop.install();
  final steps = <TestStep>[];
  await SessionLoop(
    nativeBridge: NativeBridgeService(),
    stepDelay: Duration.zero,
  ).run(
    sessionId: 's',
    targetPackage: FakeBuggyShop.package,
    maxSteps: maxSteps,
    inputFactory: inputs,
    callbacks: SessionLoopCallbacks(onStep: steps.add),
  );
  return steps;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final longName = 'A' * 70;

  test('LOGIC-001: the 70-letter name is typed and submitted, once', () async {
    final shop = FakeBuggyShop();
    final steps = await _run(shop, const InputFactory());
    final typed = steps.map((s) => s.action).where((a) => a.startsWith('Type'));

    expect(typed.where((a) => a == 'Type "$longName" into "Full name"'),
        hasLength(1));
    expect(shop.submittedNames, contains(longName));
    // A typed value never becomes a new field.
    for (final action in typed) {
      expect(
        action,
        matches(RegExp(r'into "(Email|Password|Full name|Phone number)"$')),
      );
    }
    expect(steps.length, lessThan(150));
  });

  const account = InputFactory(
    testEmail: 'test@buggyshop.in',
    testPassword: 'Buggy1234',
  );

  test('NEW-01: after logging in, restarts and opens Create account', () async {
    final shop = FakeBuggyShop(backsToExit: 2);
    final steps = await _run(shop, account);
    final actions = steps.map((s) => s.action).toList();

    final restart = actions.indexOf('Restart the app');
    expect(restart, greaterThan(actions.indexOf('Tap "Profile"')));
    expect(actions.indexOf('Tap "Create account"'), greaterThan(restart));
    expect(shop.submittedNames, contains(longName));
    expect(steps.length, lessThan(150));
  });

  test('NEW-01: waits for a slow restart instead of pressing Back', () async {
    final shop = FakeBuggyShop(backsToExit: 2)..slowStartReads = 3;
    await _run(shop, account);
    expect(shop.backWhileLoading, isFalse);
    expect(shop.submittedNames, contains(longName));
  });

  test('NEW-01: an app that keeps its state still ends, without looping', () async {
    final shop = FakeBuggyShop(backsToExit: 1000, ignoresFreshStart: true);
    final steps = await _run(shop, account);
    expect(
      steps.where((s) => s.action == 'Restart the app'),
      hasLength(1),
    );
    expect(steps.length, lessThan(150));
  });

  test('NEW-01: restarting stays inside the step limit', () async {
    final steps = await _run(FakeBuggyShop(), account, maxSteps: 8);
    expect(steps.length, lessThanOrEqualTo(8));
    expect(steps.every((s) => s.stepNumber <= 8), isTrue);
  });

  test('NEW-03: says whether it ran out of things or hit the limit', () async {
    Future<String?> reason(int maxSteps) async {
      FakeBuggyShop().install();
      String? ended;
      await SessionLoop(
        nativeBridge: NativeBridgeService(),
        stepDelay: Duration.zero,
      ).run(
        sessionId: 's',
        targetPackage: FakeBuggyShop.package,
        maxSteps: maxSteps,
        callbacks: SessionLoopCallbacks(onFinished: (r) => ended = r),
      );
      return ended;
    }

    expect(await reason(5), endStepLimit);
    expect(await reason(150), endNothingNew);
  });

  test('LOGIC-001: no long value when edge cases are off', () async {
    final shop = FakeBuggyShop();
    final steps = await _run(shop, const InputFactory(includeEdgeCases: false));
    expect(steps.where((s) => s.action.contains(longName)), isEmpty);
    expect(shop.submittedNames, contains('Alex Tester'));
  });
}
