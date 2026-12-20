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
    defaultValue:
        '415386268391-66a0bsa65oeq8ju58effqhu5ot8ob26e.apps.googleusercontent.com',
  );

  static const String modelManifestUrl = String.fromEnvironment(
    'MODEL_MANIFEST_URL',
    defaultValue:
        'https://pub-0e006ef62eec4536a8a0a27dce517ace.r2.dev/manifest.json',
  );

  static const String appScheme = 'testpilot';

  static String get termsUrl => '$apiBase/legal/terms';
  static String get privacyUrl => '$apiBase/legal/privacy';
}
