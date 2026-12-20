# TestPilot — Design-to-Screen Mapping (56 Screens)

Source design directory: `stitch_testpilot_ui_ux_design_system/`
Design system specification: `stitch_testpilot_ui_ux_design_system/testpilot_design_system.md`

Every numbered folder (`01._splash` – `56._edge_states`) maps directly to a Flutter screen, state variant, dialog, or modal bottom sheet inside `testpilot/lib/features/`.

| # | Design Folder | Feature Module | Flutter Implementation | Route / Trigger | Status |
|---|---|---|---|---|---|
| 01 | `01._splash` | `splash` | `SplashScreen` | `/splash` (initial) | Implemented |
| 02 | `02._onboarding_slide_1` | `onboarding` | `OnboardingScreen` (Slide 1) | `/onboarding` | Implemented |
| 03 | `03._onboarding_slide_2` | `onboarding` | `OnboardingScreen` (Slide 2) | `/onboarding` | Implemented |
| 04 | `04._onboarding_slide_3` | `onboarding` | `OnboardingScreen` (Slide 3) | `/onboarding` | Implemented |
| 05 | `05._welcome` | `authentication` | `WelcomeScreen` | `/welcome` | Implemented |
| 06 | `06._sign_up` | `authentication` | `SignUpScreen` | `/sign-up` | Implemented |
| 07 | `07._sign_up_error` | `authentication` | `SignUpScreen` (error state) | `/sign-up` | Implemented |
| 08 | `08._log_in` | `authentication` | `LoginScreen` | `/login` | Implemented |
| 09 | `09._log_in_error` | `authentication` | `LoginScreen` (error state) | `/login` | Implemented |
| 10 | `10._verify_email` | `authentication` | `VerifyEmailScreen` | `/verify-email` | Implemented |
| 11 | `11._verify_email_error` | `authentication` | `VerifyEmailScreen` (error state) | `/verify-email` | Implemented |
| 12 | `12._forgot_password` | `authentication` | `ForgotPasswordScreen` | `/forgot-password` | Implemented |
| 13 | `13._set_new_password` | `authentication` | `SetNewPasswordScreen` | `/set-new-password` | Implemented |
| 14 | `14._permissions_setup` | `permissions` | `PermissionsSetupScreen` | `/permissions` | Implemented |
| 15 | `15._permissions_accessibility` | `permissions` | `PermissionAccessibilityScreen` | `/permissions/accessibility` | Implemented |
| 16 | `16._permissions_restricted_settings` | `permissions` | `PermissionRestrictedSettingsScreen` | `/permissions/restricted-settings` | Implemented |
| 17 | `17._permissions_allow_bubble` | `permissions` | `PermissionAllowBubbleScreen` | `/permissions/allow-bubble` | Implemented |
| 18 | `18._ai_model_setup` | `ai_setup` | `AiModelSetupScreen` | `/ai-setup` | Implemented |
| 19 | `19._home_empty_state` | `home` | `HomeScreen` (empty state) | `/home` | Implemented |
| 20 | `20._home` | `home` | `HomeScreen` (populated state) | `/home` | Implemented |
| 21 | `21._home_test_running` | `home` | `HomeScreen` (running state) | `/home` | Implemented |
| 22 | `22._choose_an_app` | `test_creation` | `ChooseAppScreen` | `/choose-app` | Implemented |
| 23 | `23._new_test_setup` | `test_creation` | `NewTestSetupScreen` | `/new-test` | Implemented |
| 24 | `24._test_account` | `test_creation` | `TestAccountScreen` | `/test-account` | Implemented |
| 25 | `25._about_the_app` | `test_creation` | `AboutTheAppScreen` | `/about-the-app` | Implemented |
| 26 | `26._voice_goal_sheet` | `test_creation` | `VoiceGoalSheet` | Modal bottom sheet | Implemented |
| 27 | `27._ready_to_start_sheet` | `test_creation` | `ReadyToStartSheet` | Modal bottom sheet | Implemented |
| 28 | `28._live_test` | `test_execution` | `LiveTestScreen` (running state) | `/live-test` | Implemented |
| 29 | `29._live_test_crash_caught` | `test_execution` | `LiveTestScreen` (crash caught state) | `/live-test` | Implemented |
| 30 | `30._stop_test_dialog` | `test_execution` | `StopTestDialog` | Modal dialog | Implemented |
| 31 | `31._overlay_running` | `test_overlay` | `OverlayPreviewScreen` / `TestOverlayPill` (running) | `/overlay-preview` | Implemented |
| 32 | `32._overlay_bug_found` | `test_overlay` | `OverlayPreviewScreen` / `TestOverlayPill` (bug found) | `/overlay-preview` | Implemented |
| 33 | `33._overlay_crash_caught` | `test_overlay` | `OverlayPreviewScreen` / `TestOverlayPill` (crash caught) | `/overlay-preview` | Implemented |
| 34 | `34._overlay_paused` | `test_overlay` | `OverlayPreviewScreen` / `TestOverlayPill` (paused) | `/overlay-preview` | Implemented |
| 35 | `35._overlay_finished` | `test_overlay` | `OverlayPreviewScreen` / `TestOverlayPill` (finished) | `/overlay-preview` | Implemented |
| 36 | `36._otp_pause` | `test_execution` | `OtpPauseScreen` | `/otp-pause` | Implemented |
| 37 | `37._test_complete` | `test_results` | `TestCompleteScreen` (bugs found) | `/test-complete` | Implemented |
| 38 | `38._test_complete_no_bugs` | `test_results` | `TestCompleteScreen` (no bugs) | `/test-complete` | Implemented |
| 39 | `39._test_report` | `test_results` | `TestReportScreen` | `/test-report` | Implemented |
| 40 | `40._bug_detail` | `bug_management` | `BugDetailScreen` (open) | `/bug-detail` | Implemented |
| 41 | `41._bug_detail_reproduced` | `bug_management` | `BugDetailScreen` (reproduced) | `/bug-detail` | Implemented |
| 42 | `42._video_clip_player` | `video_replay` | `VideoClipPlayerScreen` | `/video-clip` | Implemented |
| 43 | `43._replay` | `bug_management` | `ReplayScreen` (reproduced) | `/replay` | Implemented |
| 44 | `44._replay_running` | `bug_management` | `ReplayScreen` (running) | `/replay` | Implemented |
| 45 | `45._replay_not_reproduced` | `bug_management` | `ReplayScreen` (not reproduced) | `/replay` | Implemented |
| 46 | `46._possible_bug_review` | `test_results` | `PossibleBugReviewScreen` | `/possible-bug` | Implemented |
| 47 | `47._screen_map` | `test_results` | `ScreenMapScreen` | `/screen-map` | Implemented |
| 48 | `48._performance` | `test_results` | `PerformanceScreen` | `/performance` | Implemented |
| 49 | `49._export_report_sheet` | `test_results` | `ExportReportSheet` | Modal bottom sheet | Implemented |
| 50 | `50._connect_github` | `github_integration` | `ConnectGithubScreen` | `/github/connect` | Implemented |
| 51 | `51._github_connected` | `github_integration` | `GithubConnectedScreen` | `/github/connected` | Implemented |
| 52 | `52._file_on_github_sheet` | `github_integration` | `FileOnGithubSheet` | Modal bottom sheet | Implemented |
| 53 | `53._file_on_github_filed` | `github_integration` | `FileOnGithubSheet` (filed `#42` state) | Modal bottom sheet | Implemented |
| 54 | `54._history` | `history` | `HistoryScreen` | `/history` | Implemented |
| 55 | `55._settings` | `settings` | `SettingsScreen` | `/settings` | Implemented |
| 56 | `56._edge_states` | `settings` | `EdgeStatesScreen` | `/edge-states` | Implemented |
