import 'package:flutter_test/flutter_test.dart';
import 'package:testpilot/engine/explorer/explorer.dart';
import 'package:testpilot/engine/explorer/input_factory.dart';
import 'package:testpilot/engine/perception/perception.dart';
import 'package:testpilot/engine/perception/screen_model.dart';

ScreenSnapshot _screen(String? value, {bool extra = false, String? title}) =>
    PerceptionEngine.fromRawSnapshot(<String, dynamic>{
      'packageName': 'app',
      'screenWidth': 1080,
      'screenHeight': 2400,
      'nodes': <Object?>[
        if (title != null)
          <Object?, Object?>{
            'nodeId': 't_1',
            'className': 'android.view.View',
            'text': title,
            'bounds': <String, int>{'left': 40, 'top': 100, 'right': 1040, 'bottom': 180},
          },
        <Object?, Object?>{
          'nodeId': 'n_1',
          'className': 'android.widget.EditText',
          'text': value,
          'hint': 'Email',
          'editable': true,
          'clickable': true,
          'bounds': <String, int>{'left': 40, 'top': 300, 'right': 1040, 'bottom': 440},
        },
        // What a keyboard adds: enough new nodes for the screen to look new.
        if (extra)
          for (var i = 0; i < 12; i++)
            <Object?, Object?>{
              'nodeId': 'k_$i',
              'className': 'android.widget.Button',
              'text': 'key $i',
              'clickable': true,
              'bounds': <String, int>{'left': 80 * i, 'top': 1900, 'right': 80 * i + 80, 'bottom': 2000},
            },
      ],
    });

void main() {
  // Long values off: here only the refill is under test.
  const explorer = RuleBasedExplorer(
    inputFactory: InputFactory(includeEdgeCases: false),
  );
  ProposedAction next(ScreenGraph graph, ScreenSnapshot screen, int step) {
    graph.findOrAdd(screen, step: step);
    return explorer.decideNext(screen: screen, graph: graph, targetPackage: 'app');
  }

  test('a filled field is not typed again when the screen looks new', () {
    final graph = ScreenGraph();
    expect(next(graph, _screen(null), 1).actionType, ExplorerActionType.type);
    final second = next(graph, _screen('a@b.in', extra: true), 2);
    expect(second.actionType, isNot(ExplorerActionType.type));
  });

  test('nor when the screen title changes as well', () {
    final graph = ScreenGraph();
    final first = next(graph, _screen(null, title: 'Login'), 1);
    final second = next(
      graph,
      _screen(first.text, extra: true, title: 'Other'),
      2,
    );
    expect(second.actionType, isNot(ExplorerActionType.type));
  });

  test('a field the app cleared is filled again', () {
    final graph = ScreenGraph();
    next(graph, _screen(null), 1);
    final again = next(graph, _screen(null, extra: true), 2);
    expect(again.actionType, ExplorerActionType.type);
  });
}
