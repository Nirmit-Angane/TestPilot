import 'screen_model.dart';

/// Converts raw Kotlin `getScreen()` maps (`screen_snapshot_v1`) into compact
/// [ScreenSnapshot] instances with stable keys, signatures, and traits.
class PerceptionEngine {
  static const int maxElements = 60;
  static const int maxLabelLength = 60;

  static ScreenSnapshot fromRawSnapshot(Map<String, dynamic> raw) {
    final screenWidth = (raw['screenWidth'] as num?)?.toInt() ?? 1080;
    final screenHeight = (raw['screenHeight'] as num?)?.toInt() ?? 2400;
    final packageName = raw['packageName']?.toString() ?? '';
    final activityName = raw['activityName']?.toString() ?? '';
    final imeVisible = raw['imeVisible'] == true;
    final imeTop = (raw['imeTop'] as num?)?.toInt();
    final secure = raw['secure'] == true;
    final timestampMs =
        (raw['timestampMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;

    final rawNodes = (raw['nodes'] as List<Object?>?) ?? const <Object?>[];
    final parsed = <ElementRef>[];

    for (final item in rawNodes) {
      if (item is! Map<Object?, Object?>) continue;
      final bounds = NodeBounds.fromDynamic(item['bounds']);
      if (bounds.width <= 0 || bounds.height <= 0) continue;

      final text = _trimOrNull(item['text']?.toString());
      final contentDesc = _trimOrNull(item['contentDesc']?.toString());
      final hint = _trimOrNull(item['hint']?.toString());
      final resId = _trimOrNull(item['resId']?.toString());
      final className = item['className']?.toString() ?? '';
      // A field's text is what was typed into it, so its hint names it first.
      final name = item['editable'] == true
          ? hint ?? contentDesc ?? text
          : text ?? contentDesc ?? hint;
      final label = _truncate(name ?? '', maxLabelLength);

      final clickable = item['clickable'] == true;
      final longClickable = item['longClickable'] == true;
      final editable = item['editable'] == true;
      final checkable = item['checkable'] == true;
      final checked = item['checked'] == true;
      final scrollable = item['scrollable'] == true;
      final focused = item['focused'] == true;
      final enabled = item['enabled'] != false;
      final visible = item['visible'] != false;

      if (!visible) continue;
      final interactive =
          clickable || longClickable || editable || checkable || scrollable;
      if (!interactive && label.isEmpty) continue;

      final key = _buildElementKey(
        resId: resId,
        className: className,
        label: label,
        editable: editable,
        bounds: bounds,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
      );

      parsed.add(
        ElementRef(
          nodeId: item['nodeId']?.toString() ?? 'n_${parsed.length + 1}',
          key: key,
          className: className,
          label: label,
          bounds: bounds,
          resId: resId,
          text: text,
          contentDesc: contentDesc,
          hint: hint,
          clickable: clickable,
          longClickable: longClickable,
          editable: editable,
          checkable: checkable,
          checked: checked,
          scrollable: scrollable,
          focused: focused,
          enabled: enabled,
          visible: visible,
        ),
      );
    }

    // Prioritize interactive elements if over budget.
    parsed.sort((ElementRef a, ElementRef b) {
      if (a.isInteractive == b.isInteractive) return 0;
      return a.isInteractive ? -1 : 1;
    });
    final kept = parsed.take(maxElements).toList();

    final features = _buildFeatures(
      kept,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
    );
    final sortedFeatures = features.toList()..sort();
    final signature = _fnv1aHex(sortedFeatures.join('\n'));
    final title = _guessTitle(kept, activityName, screenHeight);
    final traits = _computeTraits(kept, packageName: packageName);

    return ScreenSnapshot(
      timestampMs: timestampMs,
      packageName: packageName,
      activityName: activityName,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      imeVisible: imeVisible,
      imeTop: imeTop,
      secure: secure,
      title: title,
      signature: signature,
      features: features,
      elements: kept,
      allElements: parsed,
      traits: traits,
    );
  }

  static Set<String> _buildFeatures(
    List<ElementRef> elements, {
    required int screenWidth,
    required int screenHeight,
  }) {
    final features = <String>{};
    for (final el in elements) {
      final gx = _gridBucket(el.bounds.centerX, screenWidth, 10);
      final gy = _gridBucket(el.bounds.centerY, screenHeight, 20);
      // A field's label becomes its value once typed, so it never counts.
      final stableLabel = !el.editable && _isStableText(el.label)
          ? el.label.toLowerCase()
          : '';
      final flags =
          '${el.clickable ? 1 : 0}${el.editable ? 1 : 0}${el.scrollable ? 1 : 0}';
      features.add(
        '${el.className}|${el.resId ?? ''}|$gx,$gy|$flags|$stableLabel',
      );
    }
    return features;
  }

  static ScreenTraits _computeTraits(
    List<ElementRef> elements, {
    required String packageName,
  }) {
    final editableCount = elements.where((ElementRef e) => e.editable).length;
    final hasPassword = elements.any((ElementRef e) {
      final lower = '${e.label} ${e.hint ?? ''} ${e.resId ?? ''}'.toLowerCase();
      return e.editable && lower.contains('password');
    });
    final hasSubmit = elements.any((ElementRef e) {
      if (!e.clickable) return false;
      final lower = e.label.toLowerCase();
      return lower.contains('login') ||
          lower.contains('log in') ||
          lower.contains('sign in') ||
          lower.contains('continue') ||
          lower.contains('submit');
    });

    final allText = elements
        .map((ElementRef e) => e.label.toLowerCase())
        .join(' ');

    final isOtp =
        allText.contains('otp') ||
        allText.contains('verification code') ||
        allText.contains('enter code') ||
        allText.contains('one-time');
    final isCrashDialog =
        allText.contains('keeps stopping') ||
        allText.contains('has stopped');
    final isAnrDialog =
        allText.contains("isn't responding") ||
        allText.contains('not responding');
    final hasDialog =
        isCrashDialog ||
        isAnrDialog ||
        packageName == 'com.google.android.permissioncontroller' ||
        packageName == 'com.android.permissioncontroller' ||
        packageName == 'com.android.packageinstaller' ||
        packageName == 'android';

    return ScreenTraits(
      hasForm: editableCount > 0,
      isLoginForm: hasPassword && editableCount >= 2 && hasSubmit,
      isOtp: isOtp,
      isList: elements.any((ElementRef e) => e.scrollable),
      hasDialog: hasDialog,
      isBlank: elements.isEmpty,
      isCrashDialog: isCrashDialog,
      isAnrDialog: isAnrDialog,
    );
  }

  static String _guessTitle(
    List<ElementRef> elements,
    String activityName,
    int screenHeight,
  ) {
    final topCutoff = screenHeight * 0.18;
    for (final el in elements) {
      if (!el.isInteractive &&
          el.label.isNotEmpty &&
          el.bounds.top <= topCutoff) {
        return el.label;
      }
    }
    if (activityName.isNotEmpty) {
      return activityName.split('.').last;
    }
    return 'Screen';
  }

  static String _buildElementKey({
    required String? resId,
    required String className,
    required String label,
    required bool editable,
    required NodeBounds bounds,
    required int screenWidth,
    required int screenHeight,
  }) {
    if (resId != null && resId.isNotEmpty) {
      return resId;
    }
    final gx = _gridBucket(bounds.centerX, screenWidth, 10);
    final gy = _gridBucket(bounds.centerY, screenHeight, 20);
    // Typing changes a field's text (and on some apps its hint or description),
    // so a field is known only by its class and place.
    final stableAnchor = editable ? '' : label.toLowerCase();
    return 'el_${_fnv1aHex('$className|$stableAnchor|$gx,$gy')}';
  }

  static int _gridBucket(double value, int total, int buckets) {
    if (total <= 0) return 0;
    final clamped = (value / total).clamp(0.0, 0.9999);
    return (clamped * buckets).floor();
  }

  static bool _isStableText(String text) {
    if (text.isEmpty || text.length > 40) return false;
    return !RegExp(r'\d').hasMatch(text);
  }

  static String? _trimOrNull(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _truncate(String value, int maxLen) {
    if (value.length <= maxLen) return value;
    // Cut between words: half an email or password would get past the masker.
    final space = value.lastIndexOf(' ', maxLen);
    return value.substring(0, space > 0 ? space : maxLen);
  }

  static String _fnv1aHex(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
