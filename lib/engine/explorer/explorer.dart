import '../perception/screen_model.dart';
import 'input_factory.dart';

enum ExplorerActionType { tap, type, scroll, global, wait, done }

/// One proposed autonomous action selected by [RuleBasedExplorer].
class ProposedAction {
  const ProposedAction({
    required this.actionType,
    required this.reason,
    this.element,
    this.tapX,
    this.tapY,
    this.text,
    this.direction,
    this.globalActionCode,
    this.isRetry = false,
  });

  /// A second tap on a button, to submit a long value.
  final bool isRetry;

  final ExplorerActionType actionType;
  final String reason;
  final ElementRef? element;
  final double? tapX;
  final double? tapY;
  final String? text;
  final String? direction;
  final int? globalActionCode;

  String get description {
    switch (actionType) {
      case ExplorerActionType.tap:
        if (element == null && tapX != null && tapY != null) {
          return 'Tap at (${tapX!.round()}, ${tapY!.round()})';
        }
        final label = element?.label.isNotEmpty == true
            ? element!.label
            : (element?.resId ?? 'element');
        return 'Tap "$label"';
      case ExplorerActionType.type:
        final label = element?.label.isNotEmpty == true
            ? element!.label
            : (element?.resId ??
                  (tapX != null && tapY != null
                      ? '(${tapX!.round()}, ${tapY!.round()})'
                      : 'input field'));
        final isPassword = '${element?.label ?? ''} ${element?.hint ?? ''} ${element?.resId ?? ''}'
            .toLowerCase()
            .contains('pass');
        final preview = isPassword ? '••••••' : (text ?? '');
        return 'Type "$preview" into "$label"';
      case ExplorerActionType.scroll:
        return 'Scroll ${direction ?? 'forward'}';
      case ExplorerActionType.global:
        return globalActionCode == 1 ? 'Press Back' : 'Global action $globalActionCode';
      case ExplorerActionType.wait:
        return 'Wait for screen to settle';
      case ExplorerActionType.done:
        return 'Exploration complete';
    }
  }

  Map<String, Object?> toActionPayload() {
    return <String, Object?>{
      'schemaVersion': 1,
      'actionType': actionType.name,
      'nodeId': element?.nodeId,
      'resId': element?.resId,
      'fallbackLabel': element?.label,
      'bounds': element?.bounds.toMap(),
      'x': tapX,
      'y': tapY,
      'text': text,
      'direction': direction,
      'globalActionCode': globalActionCode,
    };
  }
}

/// Deterministic rule-first explorer (runs offline without requiring an LLM).
class RuleBasedExplorer {
  const RuleBasedExplorer({
    this.inputFactory = const InputFactory(),
  });

  final InputFactory inputFactory;

  static const int globalActionBack = 1;

  ProposedAction decideNext({
    required ScreenSnapshot screen,
    required ScreenGraph graph,
    required String targetPackage,
    int backCountInRow = 0,
  }) {
    final graphNode = graph.nodeFor(screen.signature);

    // 1. Handle system crash / ANR / permission dialogs first.
    if (screen.traits.isCrashDialog || screen.traits.isAnrDialog) {
      final dismissBtn = _findMatchingButton(screen.elements, <String>[
        'close app',
        'close',
        'ok',
      ]);
      if (dismissBtn != null) {
        return ProposedAction(
          actionType: ExplorerActionType.tap,
          element: dismissBtn,
          reason: 'Dismiss system crash/ANR dialog',
        );
      }
    }

    if (screen.traits.hasDialog) {
      final allowBtn = _findMatchingButton(screen.elements, <String>[
        'while using the app',
        'only this time',
        'allow',
        'ok',
        'continue',
      ]);
      if (allowBtn != null) {
        return ProposedAction(
          actionType: ExplorerActionType.tap,
          element: allowBtn,
          reason: 'Handle runtime permission or system dialog',
        );
      }
    }

    // 2. If we left the target package unexpectedly, press Back.
    if (targetPackage.isNotEmpty &&
        screen.packageName.isNotEmpty &&
        screen.packageName != targetPackage &&
        !screen.traits.hasDialog &&
        backCountInRow < 2) {
      return const ProposedAction(
        actionType: ExplorerActionType.global,
        globalActionCode: globalActionBack,
        reason: 'Return to target application',
      );
    }

    // 3. Pause/do not bypass OTP screens.
    if (screen.traits.isOtp) {
      return const ProposedAction(
        actionType: ExplorerActionType.wait,
        reason: 'OTP verification screen detected — manual input required',
      );
    }

    // 4. Fill untried editable fields before tapping submit.
    for (final el in screen.elements) {
      if (!el.editable || !el.enabled) continue;
      final state = graphNode?.elements[el.key];
      if ((state == null || !state.tried) && !graph.holdsValue(screen, el)) {
        final field = graph.fieldAsFirstSeen(screen, el);
        final input = inputFactory.nextInputFor(field);
        if (input.isNotEmpty) {
          graph.markFilled(screen, el, input);
          return ProposedAction(
            actionType: ExplorerActionType.type,
            element: field,
            text: input,
            reason: 'Populate editable form field',
          );
        }
      }
    }

    // 5. Pick highest-scoring untried clickable/checkable element.
    final candidates = screen.elements.where((ElementRef el) {
      if (!el.enabled || !el.visible) return false;
      if (!el.clickable && !el.checkable) return false;
      final lower = el.label.toLowerCase();
      if (lower == 'overview' || lower == 'recents') return false;
      final state = graphNode?.elements[el.key];
      return state == null || (!state.tried && !state.dangerous);
    }).toList();

    candidates.sort((ElementRef a, ElementRef b) {
      return _scoreElement(b).compareTo(_scoreElement(a));
    });

    // Once the normal values were submitted, and before wandering off, try one
    // long value per field and let the submit buttons be tapped again.
    if (inputFactory.includeEdgeCases &&
        (candidates.isEmpty || !_isSubmit(candidates.first))) {
      for (final el in screen.elements) {
        if (!el.editable || !el.enabled) continue;
        if (graphNode?.elements[el.key]?.dangerous ?? false) continue;
        final field = graph.fieldAsFirstSeen(screen, el);
        final value = inputFactory.longInputFor(field);
        if (value.isEmpty || !graph.takeLongTurn(screen, el)) continue;
        for (final button in screen.elements) {
          final state = graphNode?.elements[button.key];
          if (button.editable || !_isSubmit(button) || state == null) continue;
          if (state.tried && !state.dangerous) {
            state.triedCount = 0;
            state.reopened = true;
          }
        }
        return ProposedAction(
          actionType: ExplorerActionType.type,
          element: field,
          text: value,
          reason: 'Try one long value in this field',
        );
      }
    }

    if (candidates.isNotEmpty) {
      final best = candidates.first;
      return ProposedAction(
        actionType: ExplorerActionType.tap,
        element: best,
        isRetry: graphNode?.elements[best.key]?.reopened ?? false,
        reason: 'Explore untried interactive control',
      );
    }

    // 6. Scroll if there is an untried scrollable container.
    for (final el in screen.elements) {
      if (!el.scrollable || !el.enabled) continue;
      final state = graphNode?.elements[el.key];
      if (state == null || state.triedCount < 2) {
        return ProposedAction(
          actionType: ExplorerActionType.scroll,
          element: el,
          direction: 'forward',
          reason: 'Scroll container to reveal additional elements',
        );
      }
    }

    // 7. Navigate Back if we haven't exhausted Back yet, otherwise finish.
    if (backCountInRow < 1 &&
        graph.nodes.length > 1 &&
        !(graphNode?.backLeavesApp ?? false)) {
      return const ProposedAction(
        actionType: ExplorerActionType.global,
        globalActionCode: globalActionBack,
        reason: 'Backtrack to discover remaining screens',
      );
    }

    return const ProposedAction(
      actionType: ExplorerActionType.done,
      reason: 'All reachable elements on current screen explored',
    );
  }

  static const List<String> _submitWords = <String>[
    'sign in',
    'sign up',
    'login',
    'log in',
    'continue',
    'submit',
    'next',
    'create',
    'register',
    'save',
  ];

  bool _isSubmit(ElementRef el) {
    final lower = el.label.toLowerCase();
    return _submitWords.any(lower.contains);
  }

  int _scoreElement(ElementRef el) {
    final lower = el.label.toLowerCase();
    var score = 10;
    if (_isSubmit(el)) {
      score += 30;
    }
    if (el.className.toLowerCase().contains('button')) {
      score += 15;
    }
    if (lower.contains('cart') ||
        lower.contains('add') ||
        lower.contains('search')) {
      score += 10;
    }
    if (lower.contains('logout') ||
        lower.contains('sign out') ||
        lower.contains('delete')) {
      score -= 40;
    }
    return score;
  }

  ElementRef? _findMatchingButton(
    List<ElementRef> elements,
    List<String> keywords,
  ) {
    for (final keyword in keywords) {
      final re = RegExp('(^|[^a-z])${RegExp.escape(keyword)}([^a-z]|\$)');
      for (final el in elements) {
        if (!el.clickable || !el.enabled) continue;
        if (re.hasMatch(el.label.toLowerCase())) {
          return el;
        }
      }
    }
    return null;
  }
}
