import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/models/qa_models.dart';
import 'package:testpilot/core/services/native_bridge_service.dart';
import 'package:testpilot/engine/explorer/input_factory.dart';
import 'package:testpilot/engine/session_loop.dart';

import 'fake_buggyshop.dart';

Future<List<TestStep>> _run(FakeBuggyShop shop, InputFactory inputs) async {
  shop.install();
  final steps = <TestStep>[];
  await SessionLoop(
    nativeBridge: NativeBridgeService(),
    stepDelay: Duration.zero,
  ).run(
    sessionId: 's',
    targetPackage: FakeBuggyShop.package,
    maxSteps: 150,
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

  test('LOGIC-001: no long value when edge cases are off', () async {
    final shop = FakeBuggyShop();
    final steps = await _run(shop, const InputFactory(includeEdgeCases: false));
    expect(steps.where((s) => s.action.contains(longName)), isEmpty);
    expect(shop.submittedNames, contains('Alex Tester'));
  });
}
