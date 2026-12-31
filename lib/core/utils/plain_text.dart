/// Words shown to users: no Android class names, and correct plurals.
library;

/// `android.widget.FrameLayout`, `MainActivity`, `LinearLayout`...
final RegExp _className = RegExp(
  r'\b(?:[a-z_]\w*\.)+(?:[A-Z]\w*)?View\b|'
  r'\b(?:[a-z_]\w*\.)*[A-Z]\w*(?:Activity|Layout|View|ViewGroup)\b',
);

String plainNames(String text) {
  if (_className.stringMatch(text) == text) {
    final name = _plainName(text);
    return '${name[0].toUpperCase()}${name.substring(1)}';
  }
  return text
      .replaceAll(
        RegExp('(?:${_className.pattern}) screen detected'),
        'Screen opened',
      )
      .replaceAllMapped(_className, (Match m) => _plainName(m[0]!));
}

/// An activity is a screen, so keep its words; a view class says nothing.
String _plainName(String className) {
  final name = className.split('.').last;
  if (name == 'Activity' || !name.endsWith('Activity')) return 'unnamed screen';
  final words = name
      .substring(0, name.length - 'Activity'.length)
      .replaceAll(RegExp(r'(?<=[a-z0-9])(?=[A-Z])'), ' ');
  return '$words screen';
}

/// `1 bug`, `2 bugs`.
String plural(int count, String word) => '$count ${count == 1 ? word : '${word}s'}';
