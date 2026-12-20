# TestPilot — Implementation Audit (Phase 1)

**Date:** 2026-12-19
**Project Root:** `c:\Users\msi user\Documents\Github_Project\TestPilot\testpilot`
**Flutter / Dart:** Flutter `3.47.2` (stable) • Dart `3.13.2`

---

## 1. Existing Implementation

### Dependencies Already Installed (`pubspec.yaml`)
- `get: ^4.7.3` — state management, dependency injection, and named routing.
- `sqflite: ^2.4.8` — SQLite plugin (installed, no schema/tables created yet).
- `flutter_secure_storage: ^11.2.0` — Android Keystore-backed encrypted credential storage.
- `path_provider: ^2.1.7` — local document, support, and cache directories.
- `device_info_plus: ^13.3.0` — device hardware/OS metadata.
- `package_info_plus: ^10.2.2` — TestPilot package metadata.
- `shared_preferences: ^2.5.6` — non-sensitive user preferences.
- `google_fonts: ^9.0.0` — `Archivo Black`, `DM Sans`, and `JetBrains Mono`.
- `flutter_lints: ^6.0.0` (dev) — static analysis rules.

### Android & Native Bridge (`android/`)
- Application ID: `com.smoothoperator.testpilot`, `minSdk = 30`, `compileSdk`/`targetSdk` from Flutter defaults (`36`).
- `MainActivity.kt` & `NativeBridgeHandler.kt`:
  - `MethodChannel("testpilot/native")`
  - `EventChannel("testpilot/events")`
  - `deviceInfo` implemented and verified; 12 future method names explicitly return `result.notImplemented()`.

### Flutter Design System, Shared Widgets & UI (`lib/`)
- `lib/core/theme/`: `AppColors`, `AppTypography`, `AppSpacing`, `AppDimensions`, `AppTheme`.
- `lib/shared/widgets/`: `TestPilotLogo`, `HazardStripeBar`, `TpPrimaryButton`, `TpSecondaryButton`, `TpDangerButton`, `TpBottomActionBar`, `TpTextField`, `TpSearchField`, `TpStatusBadge`, `TpSeverityBadge`, `TpAiChip`, `TpCard`, `TpPrivacyNote`, `TpScaffold`.
- `lib/core/services/`: `NativeBridgeService`, `StorageService`, `TestPilotStateService` (demo/in-memory UI state).
- `lib/features/`: Complete UI screens covering Splash, Onboarding, Auth, Permissions, AI Setup, Home, Test Creation, Live Test, Overlays, Results, Bug Detail, Replay, Video Player, GitHub Integration, History, Settings, and Edge States.

---

## 2. Missing Implementation

1. **Local SQLite Database (`lib/core/database/`):**
   - Schema & migrations for `apps`, `sessions`, `test_scenarios`, `test_cases`, `screens`, `elements`, `steps`, `bugs`, `evidence`, `expectation_results`, `a11y_issues`.
2. **Core QA Domain Models:**
   - Strongly typed `TestSession`, `TestScenario`, `TestCase`, `TestStep`, `BugReport`, `TestEvidence`, `TestSummary`, `ApkMetadata`, `NativeEvent`.
3. **Module A — APK Manager (`lib/features/apk_manager/`):**
   - `.apk` file picker, readability/existence/size validation, native APK metadata inspection (`inspectApk`), installed status check, user-approved Android installer launch (`installApk`), and `ApkDetailsScreen`.
4. **Module B — Test Configuration (`lib/features/test_configuration/`):**
   - Target app summary, multiline testing objective, depth (`Quick` / `Standard` / `Deep`), 6 test categories, masked test account credentials (via `FlutterSecureStorage`), additional instructions, and pre-start safety/config validation.
5. **Module C — AI Test Planner (`lib/features/ai_planner/`):**
   - Provider-independent `AIProvider` interface, `TestInstructionParser`, `ScenarioGenerator`, `TestCaseGenerator`, `OutputValidator` (JSON validation + single retry), `RuleBasedPlanner` fallback, `SafetyGuard`, and editable `AiTestPlanPreviewScreen`.
6. **Module D — Testing Engine Integration (`lib/features/test_execution/`):**
   - Extended `NativeBridgeService` methods (`inspectApk`, `isAppInstalled`, `installApk`, `checkRecordingPermission`, `captureScreenshot`, `executeApprovedAction`, `startTestSession`, `stopTestSession`), typed `NativeEvent` stream handling from `testpilot/events`, and `TestExecutionController`.
7. **Module E — Live Monitoring (`lib/features/live_monitoring/`):**
   - Real backend event-driven live status screen, chronological `mm:ss` evidence timeline, discovered issues list, and Pause/Resume/Stop controls.
8. **Module F — Report Generation (`lib/features/reports/`):**
   - `ReportGenerator.generateMarkdown(session)` (`testpilot-report.md`), `ReportGenerator.generatePdf(session)` (`pdf` + `printing`), and `ReportPreviewScreen` with preview and share actions.

---

## 3. Dependencies to Add

- `file_picker` — Android system `.apk` file picker.
- `pdf` — Multi-page PDF QA report generation.
- `printing` — PDF preview, print, and OS share sheet integration.
- `flutter_markdown` — In-app preview of generated `testpilot-report.md`.

---

## 4. Integration Risks

| Risk | Mitigation |
|---|---|
| Kotlin native handlers (`inspectApk`, `AccessibilityService`, `MediaProjection`, `captureScreenshot`) are not yet implemented on the Android side | Surface `MissingPluginException` / `not_implemented` clearly as `NativeBridgeException`; never fake native execution success in production UI |
| `flutter_markdown` or `file_picker` API/SDK version conflicts | Resolve via `flutter pub add` without pinned stale versions and verify with `flutter analyze` + `flutter build apk --debug` |
| Sensitive test credentials leaking into SQLite or reports | Store credentials exclusively in `FlutterSecureStorage` (Android Keystore); mask in UI and exclude from SQLite/Markdown/PDF |
| Invalid or unsafe AI-generated plans | Validate JSON schema with `OutputValidator`, retry once, fall back to `RuleBasedPlanner`, and gate every action through `SafetyGuard` |

---

## 5. Recommended Implementation Order

1. **Phase 1:** Audit, add dependencies, create SQLite database schema and core QA models, verify analyzer & tests.
2. **Phase 2:** APK Manager (`ApkImport` + `ApkDetails`) and Test Configuration + validation.
3. **Phase 3:** AI Test Planner (`AIProvider`, parser, generators, validator, `RuleBasedPlanner`, `SafetyGuard`, editable Plan Preview).
4. **Phase 4:** Native Bridge extensions + `NativeEvent` models + `TestExecutionController`.
5. **Phase 5:** Live Monitoring UI + chronological evidence timeline + Discovered Issues.
6. **Phase 6:** Markdown & PDF `ReportGenerator` + `ReportPreviewScreen` + share/export.
7. **Phase 7:** Comprehensive unit/integration tests, documentation suite (`docs/`), and debug APK verification.
