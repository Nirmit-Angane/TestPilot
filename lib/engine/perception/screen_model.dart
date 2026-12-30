/// Screen bounds in Android screen pixels.
class NodeBounds {
  const NodeBounds({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  factory NodeBounds.fromDynamic(Object? raw) {
    if (raw is Map<Object?, Object?>) {
      return NodeBounds(
        left: (raw['left'] as num?)?.toInt() ?? 0,
        top: (raw['top'] as num?)?.toInt() ?? 0,
        right: (raw['right'] as num?)?.toInt() ?? 0,
        bottom: (raw['bottom'] as num?)?.toInt() ?? 0,
      );
    }
    return const NodeBounds(left: 0, top: 0, right: 0, bottom: 0);
  }

  final int left;
  final int top;
  final int right;
  final int bottom;

  int get width => right - left;
  int get height => bottom - top;
  double get centerX => (left + right) / 2.0;
  double get centerY => (top + bottom) / 2.0;

  Map<String, Object?> toMap() => <String, Object?>{
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
      };
}

/// Compact representation of one visible UI node from `getScreen()`.
class ElementRef {
  const ElementRef({
    required this.nodeId,
    required this.key,
    required this.className,
    required this.label,
    required this.bounds,
    this.resId,
    this.text,
    this.contentDesc,
    this.hint,
    this.clickable = false,
    this.longClickable = false,
    this.editable = false,
    this.checkable = false,
    this.checked = false,
    this.scrollable = false,
    this.focused = false,
    this.enabled = true,
    this.visible = true,
  });

  final String nodeId;
  final String key;
  final String className;
  final String label;
  final NodeBounds bounds;
  final String? resId;
  final String? text;
  final String? contentDesc;
  final String? hint;
  final bool clickable;
  final bool longClickable;
  final bool editable;
  final bool checkable;
  final bool checked;
  final bool scrollable;
  final bool focused;
  final bool enabled;
  final bool visible;

  bool get isInteractive =>
      enabled &&
      visible &&
      (clickable || longClickable || editable || checkable || scrollable);
}

/// Heuristic traits computed for a parsed screen snapshot.
class ScreenTraits {
  const ScreenTraits({
    this.hasForm = false,
    this.isLoginForm = false,
    this.isOtp = false,
    this.isList = false,
    this.hasDialog = false,
    this.isBlank = false,
    this.isCrashDialog = false,
    this.isAnrDialog = false,
  });

  final bool hasForm;
  final bool isLoginForm;
  final bool isOtp;
  final bool isList;
  final bool hasDialog;
  final bool isBlank;
  final bool isCrashDialog;
  final bool isAnrDialog;
}

/// Normalized screen snapshot produced by [PerceptionEngine].
class ScreenSnapshot {
  const ScreenSnapshot({
    required this.timestampMs,
    required this.packageName,
    required this.activityName,
    required this.screenWidth,
    required this.screenHeight,
    required this.imeVisible,
    required this.secure,
    required this.title,
    required this.signature,
    required this.features,
    required this.elements,
    required this.traits,
    this.imeTop,
    List<ElementRef>? allElements,
  }) : allElements = allElements ?? elements;

  /// Every parsed node. [elements] is capped, which can drop a button's words.
  final List<ElementRef> allElements;

  final int timestampMs;
  final String packageName;
  final String activityName;
  final int screenWidth;
  final int screenHeight;
  final bool imeVisible;
  final int? imeTop;
  final bool secure;
  final String title;
  final String signature;
  final Set<String> features;
  final List<ElementRef> elements;
  final ScreenTraits traits;

  static Iterable<String> _words(Iterable<ElementRef> list) => list
      .expand((ElementRef e) => [e.text, e.contentDesc, e.hint, e.resId])
      .whereType<String>();

  Iterable<ElementRef> _within(NodeBounds t) => allElements.where(
    (ElementRef e) =>
        e.bounds.left >= t.left &&
        e.bounds.top >= t.top &&
        e.bounds.right <= t.right &&
        e.bounds.bottom <= t.bottom,
  );

  /// Every word inside [el]: a row's "Delete" is often a separate child node.
  String textInside(ElementRef el) => _words(_within(el.bounds)).join(' ');

  /// Text of whatever a blind tap at ([x], [y]) would hit, for SafetyGuard.
  /// Null when nothing identifiable is there, so the tap must be rejected.
  String? textUnderPoint(double x, double y) {
    bool tappable(ElementRef e) =>
        e.clickable || e.longClickable || e.checkable || e.editable;
    final hits = allElements.where((ElementRef e) {
      final b = e.bounds;
      return x >= b.left && x < b.right && y >= b.top && y < b.bottom;
    }).toList();
    if (!hits.any((ElementRef e) => tappable(e) || e.label.isNotEmpty)) {
      return null;
    }
    // A button's words are often separate child nodes, so include what lies
    // inside the smallest tappable element under the point.
    final targets = hits.where(tappable).toList()
      ..sort(
        (ElementRef a, ElementRef b) => (a.bounds.width * a.bounds.height)
            .compareTo(b.bounds.width * b.bounds.height),
      );
    if (targets.isNotEmpty) hits.addAll(_within(targets.first.bounds));
    return _words(hits).join(' ');
  }
}

/// Per-element exploration state tracked inside [ScreenGraphNode].
class ElementState {
  ElementState({
    this.triedCount = 0,
    this.leavesApp = false,
    this.dangerous = false,
    this.lastOutcome,
  });

  /// Set when a tried button is put back to be tapped with a long value.
  bool reopened = false;

  /// A button that can be tapped (not a field or a scroll area).
  bool tappable = false;

  int triedCount;
  bool leavesApp;
  bool dangerous;
  String? lastOutcome;

  bool get tried => triedCount > 0;
}

/// Node in the explored app screen graph.
class ScreenGraphNode {
  ScreenGraphNode({
    required this.id,
    required this.signature,
    required this.title,
    required this.features,
    required this.firstStep,
    this.packageName = '',
    this.visits = 1,
    Map<String, ElementState>? elements,
  }) : elements = elements ?? <String, ElementState>{};

  final String id;
  final String signature;
  final String title;
  final Set<String> features;
  final int firstStep;
  final String packageName;
  int visits;

  /// Back from here closed the app, so do not press it again.
  bool backLeavesApp = false;
  final Map<String, ElementState> elements;

  bool get hasUntriedInteractive =>
      elements.values.any((ElementState s) => !s.tried && !s.dangerous);
}

/// Directed transition between two screens via an element key.
class ScreenEdge {
  const ScreenEdge({
    required this.fromSignature,
    required this.elementKey,
    required this.toSignature,
    required this.step,
  });

  final String fromSignature;
  final String elementKey;
  final String toSignature;
  final int step;
}

/// In-memory screen graph supporting fuzzy Jaccard screen matching.
class ScreenGraph {
  final Map<String, ScreenGraphNode> _nodes = <String, ScreenGraphNode>{};
  final List<ScreenEdge> _edges = <ScreenEdge>[];
  final Map<String, String> _aliases = <String, String>{};
  final Map<String, ElementRef> _fields = <String, ElementRef>{};
  final Set<String> _filled = <String>{};
  final Set<String> _longTried = <String>{};

  /// The node for [signature], including screens matched by similarity.
  ScreenGraphNode? nodeFor(String signature) =>
      _nodes[_aliases[signature] ?? signature];

  String _fieldId(ScreenSnapshot screen, ElementRef el) =>
      '${screen.title}|${el.key}';

  /// What was typed, by element key, for when the screen's title changes too.
  final Map<String, Set<String>> _typed = <String, Set<String>>{};

  /// [el] with the name it had when first seen, before anything was typed.
  ElementRef fieldAsFirstSeen(ScreenSnapshot screen, ElementRef el) {
    final first = _fields.putIfAbsent(_fieldId(screen, el), () => el);
    return ElementRef(
      nodeId: el.nodeId,
      key: el.key,
      className: el.className,
      label: first.label,
      bounds: el.bounds,
      resId: el.resId,
      text: el.text,
      contentDesc: first.contentDesc,
      hint: first.hint,
      clickable: el.clickable,
      editable: el.editable,
      enabled: el.enabled,
      visible: el.visible,
    );
  }

  /// A filled field still shows what was typed, even if the keyboard made the
  /// screen look new. An app that cleared it gets it filled again.
  bool holdsValue(ScreenSnapshot screen, ElementRef el) {
    final text = el.text;
    if (text == null || text.isEmpty) return false;
    final id = _fieldId(screen, el);
    if (_filled.contains(id) && text != _fields[id]?.text) return true;
    // A password shows as one dot for each character.
    final dots = RegExp(r'^•+$').hasMatch(text);
    return _typed[el.key]?.any(
          (String v) => text == v || (dots && text.length == v.length),
        ) ??
        false;
  }

  void markFilled(ScreenSnapshot screen, ElementRef el, String value) {
    _filled.add(_fieldId(screen, el));
    _typed.putIfAbsent(el.key, () => <String>{}).add(value);
  }

  /// True once per field, and only after it was filled with a normal value.
  bool takeLongTurn(ScreenSnapshot screen, ElementRef el) {
    final id = _fieldId(screen, el);
    return _filled.contains(id) && _longTried.add(id);
  }

  Map<String, ScreenGraphNode> get nodes =>
      Map<String, ScreenGraphNode>.unmodifiable(_nodes);
  List<ScreenEdge> get edges => List<ScreenEdge>.unmodifiable(_edges);

  ScreenGraphNode findOrAdd(ScreenSnapshot snapshot, {required int step}) {
    final exact = _nodes[snapshot.signature];
    if (exact != null) {
      exact.visits += 1;
      _mergeElements(exact, snapshot.elements);
      return exact;
    }

    for (final existing in _nodes.values) {
      if (jaccardSimilarity(existing.features, snapshot.features) >= 0.85) {
        existing.visits += 1;
        _mergeElements(existing, snapshot.elements);
        _aliases[snapshot.signature] = existing.signature;
        return existing;
      }
    }

    final node = ScreenGraphNode(
      id: 'scr_${_nodes.length + 1}',
      signature: snapshot.signature,
      title: snapshot.title,
      features: snapshot.features,
      firstStep: step,
      packageName: snapshot.packageName,
    );
    _mergeElements(node, snapshot.elements);
    _nodes[snapshot.signature] = node;
    return node;
  }

  void markTried({
    required String screenSignature,
    required String elementKey,
    String? outcome,
    bool leavesApp = false,
    bool dangerous = false,
  }) {
    final node = nodeFor(screenSignature);
    if (node == null) return;
    final state = node.elements.putIfAbsent(elementKey, ElementState.new);
    state.triedCount += 1;
    if (outcome != null) state.lastOutcome = outcome;
    if (leavesApp) state.leavesApp = true;
    if (dangerous) state.dangerous = true;
  }

  void recordEdge(ScreenEdge edge) {
    _edges.add(edge);
  }

  static double jaccardSimilarity(Set<String> a, Set<String> b) {
    if (a.isEmpty && b.isEmpty) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;
    final intersection = a.intersection(b).length;
    final union = a.union(b).length;
    return union == 0 ? 0.0 : intersection / union;
  }

  void _mergeElements(ScreenGraphNode node, List<ElementRef> elements) {
    for (final el in elements) {
      if (!el.isInteractive) continue;
      final state = node.elements.putIfAbsent(el.key, ElementState.new);
      final name = el.label.toLowerCase();
      if ((el.clickable || el.checkable) &&
          !el.editable &&
          name != 'overview' &&
          name != 'recents') {
        state.tappable = true;
      }
    }
  }

  /// Buttons of [package] that were seen but never tapped.
  int untappedButtons(String package) => _nodes.values
      .where((ScreenGraphNode n) => n.packageName == package)
      .expand((ScreenGraphNode n) => n.elements.values)
      .where((ElementState s) => s.tappable && !s.tried && !s.dangerous)
      .length;
}
