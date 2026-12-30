import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/engine/perception/perception.dart';

void main() {
  test('a row with no name of its own still shows its words to the guard', () {
    Map<Object?, Object?> node(String id, String? text, bool row, int top) =>
        <Object?, Object?>{
          'nodeId': id,
          'className': 'android.view.View',
          'text': text,
          'clickable': row,
          'bounds': <String, int>{'left': 0, 'top': top, 'right': 900, 'bottom': top + 100},
        };
    final screen = PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': 'app',
      'nodes': <Object?>[
        node('row', null, true, 100),
        node('words', 'Delete', false, 100),
        node('other', 'Profile', false, 600),
      ],
    });
    final row = screen.elements.firstWhere((e) => e.nodeId == 'row');
    expect(screen.textInside(row), 'Delete');
  });
}
