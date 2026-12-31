import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/core/utils/plain_text.dart';

void main() {
  test('UI-122: class names never reach the user', () {
    expect(plainNames('android.widget.FrameLayout'), 'Unnamed screen');
    expect(plainNames('com.example.shop.MainActivity'), 'Main screen');
    expect(plainNames('App crash on LinearLayout'), 'App crash on unnamed screen');
    expect(plainNames('android.view.View screen detected'), 'Screen opened');
    // Ordinary words and app ids stay as they are.
    expect(plainNames('Preview com.example.shop'), 'Preview com.example.shop');
    expect(plainNames('Tap "View"'), 'Tap "View"');
  });

  test('NEW-08: counts use the right plural', () {
    expect(plural(1, 'bug'), '1 bug');
    expect(plural(2, 'screen'), '2 screens');
    expect(plural(0, 'step'), '0 steps');
  });
}
