import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/shared/widgets/tp_inputs.dart';

void main() {
  testWidgets('a dialog with a text field is only as tall as it needs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AlertDialog(
          title: Text('Add never-tap word'),
          content: TpTextField(hintText: 'e.g. Subscribe'),
        ),
      ),
    );
    expect(tester.getSize(find.byType(TpTextField)).height, lessThan(80));
  });
}
