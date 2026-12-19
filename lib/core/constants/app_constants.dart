/// Application-wide static constants for TestPilot.
abstract final class AppConstants {
  /// Human-readable product name.
  static const String appName = 'TestPilot';

  /// Product tagline.
  static const String tagline = 'Install your app. The phone tests it by itself.';

  /// Android application ID configured in Gradle.
  static const String androidApplicationId = 'com.smoothoperator.testpilot';

  /// Minimum supported Android API level (Android 11).
  static const int minAndroidSdk = 30;

  /// Current milestone identifier for the temporary foundation screen.
  static const String phaseLabel = 'Phase 0 • Foundation';

  /// Local SQLite database filename reserved for future test run persistence.
  static const String databaseFileName = 'testpilot.db';
}
