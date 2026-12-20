/// Public compile-time configuration for the TestPilot backend and OAuth.
///
/// Only public client identifiers belong here — never embed secrets.
abstract final class Env {
  static const String apiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://test-pilot-backend.vercel.app/v1',
  );

  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  static const String appScheme = 'testpilot';

  static String get termsUrl => '$apiBase/legal/terms';
  static String get privacyUrl => '$apiBase/legal/privacy';
}
