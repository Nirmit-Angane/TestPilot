/// Corner radii, touch targets, and motion durations from `testpilot_design_system.md`.
abstract final class AppDimensions {
  // Corner radii
  static const double radiusChip = 8.0;
  static const double radiusInput = 12.0;
  static const double radiusThumbnail = 12.0;
  static const double radiusButton = 14.0;
  static const double radiusCard = 16.0;
  static const double radiusCardLg = 20.0;
  static const double radiusDialog = 24.0;
  static const double radiusSheet = 28.0;
  static const double radiusFull = 9999.0;

  // Component sizing
  static const double minTouchTarget = 48.0;
  static const double buttonHeight = 52.0;
  static const double inputHeight = 52.0;
  static const double overlayBubbleSize = 56.0;
  static const double bottomNavHeight = 68.0;

  // Motion durations
  static const Duration pressFeedback = Duration(milliseconds: 100);
  static const Duration controlTransition = Duration(milliseconds: 200);
  static const Duration sheetEnter = Duration(milliseconds: 300);
  static const Duration screenTransition = Duration(milliseconds: 350);
  static const Duration bigStateChange = Duration(milliseconds: 600);
}
