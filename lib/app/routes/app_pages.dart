import 'package:get/get.dart';

import '../../features/ai_planner/views/ai_test_plan_preview_screen.dart';
import '../../features/ai_setup/ai_model_setup_screen.dart';
import '../../features/apk_manager/views/apk_details_screen.dart';
import '../../features/apk_manager/views/apk_import_screen.dart';
import '../../features/authentication/login_screen.dart';
import '../../features/authentication/password_reset_screens.dart';
import '../../features/authentication/sign_up_screen.dart';
import '../../features/authentication/verify_email_screen.dart';
import '../../features/authentication/welcome_screen.dart';
import '../../features/bug_management/bug_detail_screen.dart';
import '../../features/bug_management/replay_screen.dart';
import '../../features/github_integration/github_screens.dart';
import '../../features/history/history_screen.dart';
import '../../features/home/views/home_view.dart';
import '../../features/live_monitoring/views/live_monitoring_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/permissions/permissions_guided_screens.dart';
import '../../features/permissions/permissions_setup_screen.dart';
import '../../features/reports/views/report_preview_screen.dart';
import '../../features/settings/edge_states_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/test_configuration/views/test_configuration_screen.dart';
import '../../features/test_creation/about_app_screen.dart';
import '../../features/test_creation/choose_app_screen.dart';
import '../../features/test_creation/new_test_setup_screen.dart';
import '../../features/test_creation/test_account_screen.dart';
import '../../features/test_execution/live_test_screen.dart';
import '../../features/test_execution/otp_pause_screen.dart';
import '../../features/test_overlay/overlay_preview_screen.dart';
import '../../features/test_results/analytics_screens.dart';
import '../../features/test_results/test_complete_screen.dart';
import '../../features/test_results/test_report_screen.dart';
import '../../features/video_replay/video_clip_player_screen.dart';
import 'app_routes.dart';

/// Complete GetX route table for all TestPilot screens.
abstract final class AppPages {
  static const String initial = AppRoutes.splash;

  static final List<GetPage<dynamic>> routes = <GetPage<dynamic>>[
    GetPage<dynamic>(
      name: AppRoutes.splash,
      page: () => const SplashScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.onboarding,
      page: () => const OnboardingScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.welcome,
      page: () => const WelcomeScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.signUp,
      page: () => const SignUpScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.login,
      page: () => const LoginScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.verifyEmail,
      page: () => const VerifyEmailScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.forgotPassword,
      page: () => const ForgotPasswordScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.setNewPassword,
      page: () => const SetNewPasswordScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.permissions,
      page: () => const PermissionsSetupScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.permissionAccessibility,
      page: () => const PermissionAccessibilityScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.permissionRestrictedSettings,
      page: () => const PermissionRestrictedSettingsScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.permissionAllowBubble,
      page: () => const PermissionAllowBubbleScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.aiSetup,
      page: () => const AiModelSetupScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.home,
      page: () => const HomeView(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.chooseApp,
      page: () => const ChooseAppScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.newTest,
      page: () => const NewTestSetupScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.testAccount,
      page: () => const TestAccountScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.aboutApp,
      page: () => const AboutTheAppScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.liveTest,
      page: () => const LiveTestScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.otpPause,
      page: () => const OtpPauseScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.overlayPreview,
      page: () => const OverlayPreviewScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.testComplete,
      page: () => const TestCompleteScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.testReport,
      page: () => const TestReportScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.bugDetail,
      page: () => const BugDetailScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.videoClip,
      page: () => const VideoClipPlayerScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.replay,
      page: () => const ReplayScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.possibleBug,
      page: () => const PossibleBugReviewScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.screenMap,
      page: () => const ScreenMapScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.performance,
      page: () => const PerformanceScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.connectGithub,
      page: () => const ConnectGithubScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.githubConnected,
      page: () => const GithubConnectedScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.history,
      page: () => const HistoryScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.settings,
      page: () => const SettingsScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.edgeStates,
      page: () => const EdgeStatesScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.apkImport,
      page: () => const ApkImportScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.apkDetails,
      page: () => const ApkDetailsScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.testConfiguration,
      page: () => const TestConfigurationScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.aiTestPlanPreview,
      page: () => const AiTestPlanPreviewScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.liveMonitoring,
      page: () => const LiveMonitoringScreen(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.reportPreview,
      page: () => const ReportPreviewScreen(),
    ),
  ];
}
