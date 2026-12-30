import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:testpilot/core/theme/app_colors.dart';
import 'package:testpilot/core/theme/app_theme.dart';
import 'package:testpilot/shared/widgets/tp_buttons.dart';
import 'package:testpilot/shared/widgets/tp_snack.dart';

/// 320 dp wide, text scale 2.0: the worst case the audit used.
void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

Widget _app(Widget home) => GetMaterialApp(theme: AppTheme.dark, home: home);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    Get.reset();
    Get.testMode = true;
  });
  tearDown(Get.reset);

  testWidgets('UI-102: button text wraps to a second line', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Column(
            children: <Widget>[
              TpPrimaryButton(label: 'Create account', onPressed: () {}),
              TpSecondaryButton(
                label: 'Continue in rules-only mode',
                icon: Icons.upload_file,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final label = tester.widget<Text>(find.text('Continue in rules-only mode'));
    expect(label.maxLines, 2);
    expect(tester.getSize(find.byType(OutlinedButton)).height, greaterThan(56));
    expect(tester.takeException(), isNull);
  });

  testWidgets('UI-021: a selected chip is yellow with dark text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FilterChip(
            label: const Text('Has critical bugs'),
            selected: true,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    final context = tester.element(find.text('Has critical bugs'));
    expect(DefaultTextStyle.of(context).style.color, AppColors.textOnYellow);
    final ink = tester.widget<Ink>(
      find.descendant(of: find.byType(FilterChip), matching: find.byType(Ink)),
    );
    expect((ink.decoration! as ShapeDecoration).color, AppColors.yellow500);
  });

  testWidgets('UI-101: messages are solid and at the top', (tester) async {
    _smallPhone(tester);
    await tester.pumpWidget(_app(const Scaffold()));
    tpSnack('Saved', 'Saved as testpilot-report.md inside TestPilot.');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final bar = tester.widget<GetSnackBar>(find.byType(GetSnackBar));
    expect(bar.barBlur, 0);
    expect(bar.backgroundColor, AppColors.surface3);
    expect(bar.snackPosition, SnackPosition.TOP);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
