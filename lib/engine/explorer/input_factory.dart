import '../perception/screen_model.dart';

/// Generates realistic and edge-case test inputs for editable UI fields.
class InputFactory {
  const InputFactory({
    this.testEmail,
    this.testPassword,
    this.includeEdgeCases = true,
    this.includeWrongLogin = false,
  });

  final String? testEmail;
  final String? testPassword;
  final bool includeEdgeCases;
  final bool includeWrongLogin;

  /// The one over-long value tried after the normal one. Empty for codes.
  String longInputFor(ElementRef field) {
    final hint = '${field.label} ${field.hint ?? ''} ${field.resId ?? ''}'
        .toLowerCase();
    if (hint.contains('otp') || hint.contains('code')) return '';
    if (hint.contains('mail')) return '${'a' * 64}@example.com';
    if (hint.contains('phone') || hint.contains('mobile')) return '9' * 30;
    return 'A' * 70;
  }

  String nextInputFor(ElementRef field, {int attempt = 0}) {
    final hint = '${field.label} ${field.hint ?? ''} ${field.resId ?? ''}'
        .toLowerCase();

    if (hint.contains('password') || hint.contains('pass')) {
      if (attempt == 1 && includeWrongLogin) return '123';
      return testPassword ?? 'TestPilot!2026';
    }
    if (hint.contains('email') || hint.contains('mail') || hint.contains('@')) {
      if (attempt == 1 && includeWrongLogin) return 'invalid-email';
      return testEmail ?? 'qa.tester@example.com';
    }
    if (hint.contains('phone') || hint.contains('mobile')) {
      if (attempt > 0 && includeEdgeCases) return '123';
      return '9876543210';
    }
    if (hint.contains('search') || hint.contains('query')) {
      return attempt == 0 ? 'shoes' : 'nonexistent_item_xyz_999';
    }
    if (hint.contains('username') ||
        hint.contains('login') ||
        hint.contains('user')) {
      if (testEmail != null &&
          testEmail!.trim().isNotEmpty &&
          !testEmail!.contains('@')) {
        if (attempt == 1 && includeWrongLogin) return '';
        return testEmail!.trim();
      }
      if (attempt > 0 && includeEdgeCases) {
        return 'A' * 70;
      }
      return 'Alex Tester';
    }
    if (hint.contains('name')) {
      if (attempt > 0 && includeEdgeCases) {
        return 'A' * 70;
      }
      return 'Alex Tester';
    }
    if (hint.contains('otp') || hint.contains('code')) {
      // Never auto-bypass OTP; caller pauses on OTP screens.
      return '';
    }

    return attempt > 0 && includeEdgeCases ? 'B' * 65 : 'TestPilot input';
  }
}
