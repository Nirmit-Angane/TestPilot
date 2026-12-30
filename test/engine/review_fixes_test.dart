import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/engine/perception/perception.dart';

Map<Object?, Object?> _node(int i, String? text, {bool button = false, int top = 0}) =>
    <Object?, Object?>{
      'nodeId': 'n_$i',
      'className': 'android.view.View',
      'text': text,
      'clickable': button,
      'bounds': <String, int>{'left': 0, 'top': top, 'right': 900, 'bottom': top + 100},
    };

void main() {
  test('the tap guard still sees a button word on a very busy screen', () {
    final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': 'app',
      'nodes': <Object?>[
        // 70 buttons fill the element budget before any plain text.
        for (var i = 0; i < 70; i++) _node(i, 'b$i', button: true, top: 200 * (i + 1)),
        _node(98, null, button: true, top: 20000),
        _node(99, 'Pay now', top: 20000),
      ],
    });
    expect(screen.textUnderPoint(10, 20010), contains('Pay now'));
  });

  test('a long label is cut between words, so no half email is left', () {
    final label = 'Signed in to the shop of the day as customer someone.long@buggyshop.in';
    final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': 'app',
      'nodes': <Object?>[_node(1, label)],
    });
    expect(screen.elements.single.label, isNot(contains('someone')));
  });
}
