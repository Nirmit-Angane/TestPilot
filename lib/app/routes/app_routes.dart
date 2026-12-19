/// Named route constants covering all TestPilot flows.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String welcome = '/welcome';
  static const String signUp = '/sign-up';
  static const String login = '/login';
  static const String verifyEmail = '/verify-email';
  static const String forgotPassword = '/forgot-password';
  static const String setNewPassword = '/set-new-password';

  static const String permissions = '/permissions';
  static const String permissionAccessibility = '/permissions/accessibility';
  static const String permissionRestrictedSettings =
      '/permissions/restricted-settings';
  static const String permissionAllowBubble = '/permissions/allow-bubble';
  static const String aiSetup = '/ai-setup';

  static const String home = '/';
  static const String chooseApp = '/choose-app';
  static const String newTest = '/new-test';
  static const String testAccount = '/test-account';
  static const String aboutApp = '/about-the-app';

  static const String liveTest = '/live-test';
  static const String otpPause = '/otp-pause';
  static const String overlayPreview = '/overlay-preview';

  static const String testComplete = '/test-complete';
  static const String testReport = '/test-report';
  static const String bugDetail = '/bug-detail';
  static const String videoClip = '/video-clip';
  static const String replay = '/replay';
  static const String possibleBug = '/possible-bug';
  static const String screenMap = '/screen-map';
  static const String performance = '/performance';

  static const String connectGithub = '/github/connect';
  static const String githubConnected = '/github/connected';

  static const String history = '/history';
  static const String settings = '/settings';
  static const String edgeStates = '/edge-states';

  // QA APK -> AI Plan -> Live Monitoring -> Report workflow
  static const String apkImport = '/apk-import';
  static const String apkDetails = '/apk-details';
  static const String testConfiguration = '/test-configuration';
  static const String aiTestPlanPreview = '/ai-test-plan-preview';
  static const String liveMonitoring = '/live-monitoring';
  static const String reportPreview = '/report-preview';
}
