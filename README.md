# TestPilot

**Install your app. The phone tests it by itself.**

TestPilot is an autonomous Android QA testing application built with Flutter, GetX, and a native Android Kotlin automation layer. It inspects APKs or installed apps, plans test scenarios using an on-device LiteRT-LM model (Gemma 4 E2B) with deterministic rule-based fallback, drives target apps via Android `AccessibilityService`, records video/screenshot/logcat bug evidence, and generates exportable Markdown and PDF QA reports.

---

## Key Capabilities

1. **APK & Installed App Inspection**
   - Import `.apk` files or pick an already-installed launchable app on the device.
   - Reads real package metadata (`appName`, `packageName`, `versionName`, `versionCode`, `minSdk`, install status) via Android `PackageManager` (`ApkInspector.kt`).
2. **On-Device AI Model Setup & Inference (Gemma 4 E2B via LiteRT-LM)**
   - Configured via `MODEL_MANIFEST_URL` in `lib/core/config/env.dart` (defaults to the public Cloudflare R2 manifest, no login or embedded cloud keys).
   - Checks `<app external files dir>/models/gemma-4-E2B-it.litertlm` first (supports `adb push` pre-staging).
   - Enforces free-storage preflight (`>= 4 GB` / `minFreeStorageBytes` from manifest) before downloading ~2.5 GB.
   - Downloads via a persistent Android Foreground Service (`ModelDownloadService.kt`) with notification progress, **Pause/Resume** over HTTP `Range`, and **SHA-256 verification** before loading into `com.google.ai.edge.litertlm:litertlm-android` (`LocalLlmManager.kt`).
   - Always supports **rules-only offline mode** (`RuleBasedPlanner`, `RuleBasedExplorer`, `RuleBasedAiService`) if the device is offline or no model is downloaded.
3. **AI & Rule-Based Test Planning**
   - `AiPlannerController` + `ScenarioGenerator` prefer the on-device `OnDeviceAiProvider` (Gemma 4 E2B), optionally fall back to developer `GroqAiProvider` if a key is stored in Android Keystore, and always fall back deterministically to `RuleBasedPlanner`.
   - `OutputValidator` validates strict JSON plans and `SafetyGuard` blocks unsafe actions (real payments, account deletion, OTP/CAPTCHA bypass).
4. **Autonomous Exploration & Bug Evidence Capture**
   - `SessionLoop` runs perception (`PerceptionEngine`), action execution (`ActionRunner` -> `TestPilotAccessibilityService`), safety masking (`CredentialMasker`), and fault oracles (`CrashOracle`, `A11yOracle`, `StuckOracle`).
   - `SessionForegroundService.kt` keeps the test loop alive while the target app is in the foreground; `OverlayController.kt` renders live status; `RecorderService.kt` (`MediaProjection`) and `ClipTrimmer.kt` capture and trim MP4 bug clips; `LogcatReader.kt` collects logs.
5. **Reports, History & Backend Account Sync**
   - Persists sessions, steps, bugs, and evidence locally in SQLite (`sqflite` via `TestPilotDatabase`) and exports Markdown/PDF reports (`ReportGenerator`, `pdf`, `printing`).
   - Optional account authentication (Email/Password, Google Sign-In, GitHub OAuth deep links), JWT single-flight refresh (`ApiClient`), and `SettingsSyncService` (`GET/PUT /v1/me/settings`) — local testing and on-device model setup always work without an account.

---

## Architecture Overview

```text
┌──────────────────────────────────────────────────────────────────────┐
│ Flutter / Dart Layer (GetX)                                          │
│                                                                      │
│  UI Features (Splash, Onboarding, Auth, Permissions, AI Setup C.5,   │
│  APK Manager, Test Config, Plan Preview, Live Monitoring, Reports)   │
│                                                                      │
│  Engine Core (lib/engine/)                                           │
│  ├── SessionLoop          ├── PerceptionEngine / ScreenSnapshot      │
│  ├── RuleBasedExplorer    ├── ActionRunner                           │
│  ├── Oracles (Crash/A11y) └── CompositeAiService / RuleBasedAiService│
│                                                                      │
│  Services (lib/core/services/ & lib/features/ai_setup/services/)     │
│  ├── ModelManagerService  ├── NativeBridgeService                    │
│  ├── PublicApiService     ├── AuthService / SettingsSyncService      │
│  └── StorageService       └── TestPilotStateService                  │
└───────────────────────────┬──────────────────────────────────────────┘
                            │ MethodChannel('testpilot/native')
                            │ EventChannel('testpilot/events')
┌───────────────────────────▼──────────────────────────────────────────┐
│ Android Native Kotlin Layer (com.smoothoperator.testpilot)           │
│                                                                      │
│  ├── MainActivity.kt               (Channels & MediaProjection flow) │
│  ├── NativeBridgeHandler.kt        (Platform channel router)         │
│  ├── LocalLlmManager.kt            (LiteRT-LM Engine: GPU -> CPU)    │
│  ├── ModelDownloadService.kt       (dataSync FGS, HTTP Range, SHA256)│
│  ├── TestPilotAccessibilityService (UI tree + tap/type/global action)│
│  ├── SessionForegroundService.kt   (specialUse FGS keep-alive)       │
│  ├── RecorderService.kt / ClipTrimmer.kt (MediaProjection + MP4 trim)│
│  ├── ApkInspector.kt               (PackageManager & APK metadata)   │
│  ├── OverlayController.kt          (Floating test bubble)            │
│  └── LogcatReader.kt               (Crash & runtime log collection)  │
└──────────────────────────────────────────────────────────────────────┘
```

---

## Tech Stack

| Layer | Technologies |
|---|---|
| **Framework & State** | Flutter (Dart `^3.13.2`), `get` (`^4.7.3`) |
| **On-Device LLM Runtime** | `com.google.ai.edge.litertlm:litertlm-android:0.21.0` (Gemma 4 E2B `.litertlm`) |
| **Networking & Crypto** | `dio` (`^5.11.1`), `crypto` (`^3.0.8`) |
| **Local Persistence** | `sqflite` (`^2.4.8`), `flutter_secure_storage` (`^11.2.0`), `shared_preferences` (`^2.5.6`), `path_provider` (`^2.1.7`) |
| **Media & Reporting** | `video_player` (`^2.14.1`), `pdf` (`^3.14.0`), `printing` (`^6.0.0`), `flutter_markdown` (`^0.7.7+1`) |
| **Platform & Auth** | `file_picker` (`^13.6.3`), `device_info_plus` (`^13.3.0`), `package_info_plus` (`^10.2.2`), `google_sign_in` (`^7.2.0`), `app_links` (`^7.2.2`), `url_launcher` (`^6.3.3`) |
| **Android Target** | `minSdk = 30` (Android 11+), Java 17, AGP 9.1.0, Kotlin 2.4.0 |

---

## Project Directory Structure

```text
TestPilot/
├── lib/
│   ├── main.dart                                 # App entry point & initialization
│   ├── app/
│   │   ├── app.dart                              # GetMaterialApp root & dark theme
│   │   ├── bindings/initial_binding.dart         # Global GetX DI & startup model check
│   │   └── routes/                               # AppRoutes & AppPages
│   ├── core/
│   │   ├── config/env.dart                       # Compile-time config (API_BASE, MODEL_MANIFEST_URL, etc.)
│   │   ├── constants/                            # AppConstants & ChannelConstants
│   │   ├── database/testpilot_database.dart      # SQLite schema & persistence
│   │   ├── models/                               # NativeDeviceInfo, backend & QA models
│   │   ├── network/                              # ApiClient (JWT refresh) & ApiError
│   │   ├── services/                             # NativeBridge, PublicApi, Auth, Storage, State
│   │   └── theme/                                # Dark-slate + yellow-500 design system tokens
│   ├── engine/
│   │   ├── session_loop.dart                     # Autonomous explore-act-verify loop
│   │   ├── ai/ai_service.dart                    # AiService, RuleBasedAiService, CompositeAiService
│   │   ├── explorer/                             # RuleBasedExplorer & InputFactory
│   │   ├── perception/                           # PerceptionEngine & ScreenSnapshot
│   │   ├── actions/action_runner.dart            # Validated action dispatch
│   │   ├── oracles/oracles.dart                  # Crash, A11y, and UI fault oracles
│   │   └── safety/credential_masker.dart         # Sensitive credential & key redaction
│   ├── features/
│   │   ├── splash/ & onboarding/                 # Branded splash & 3-slide onboarding
│   │   ├── authentication/                       # Welcome, signup, login, email verify, reset
│   │   ├── permissions/                          # Guided Android permission setup (Step 1 of 2)
│   │   ├── ai_setup/                             # C.5 model setup (Step 2 of 2) & ModelManagerService
│   │   ├── home/, history/, settings/            # Dashboard, run history, settings & edge states
│   │   ├── apk_manager/                          # APK import & metadata inspection
│   │   ├── test_creation/ & test_configuration/  # Target app selection, objective, depth, safety
│   │   ├── ai_planner/                           # OnDeviceAiProvider, GroqAiProvider, RuleBasedPlanner
│   │   ├── test_execution/, test_overlay/, live_monitoring/
│   │   └── test_results/, bug_management/, video_replay/, reports/, github_integration/
│   └── shared/                                   # Reusable TestPilot UI widgets & models
├── android/app/src/main/
│   ├── AndroidManifest.xml                       # Permissions, Accessibility, FGS declarations
│   └── kotlin/com/smoothoperator/testpilot/      # Native bridge, LiteRT-LM, FGS, recorder, overlay
├── test/                                         # Unit and widget test suites
├── docs/                                         # Detailed engineering audits & bridge contracts
├── TestPilot_Unified_Implementation_Master_Plan.md
├── TestPilot_Backend_PRD.md
└── TestPilot_Engine_and_AI_Design.md
```

---

## Configuration & Environment Flags

All public configuration lives in `lib/core/config/env.dart` via `--dart-define`:

| Flag | Default | Purpose |
|---|---|---|
| `API_BASE` | `https://test-pilot-backend.vercel.app/v1` | Backend base URL for auth & settings sync |
| `MODEL_MANIFEST_URL` | `https://pub-0e006ef62eec4536a8a0a27dce517ace.r2.dev/manifest.json` | Public unauthenticated R2 manifest for Gemma 4 E2B |
| `GOOGLE_WEB_CLIENT_ID` | `""` | Public Google OAuth Web Client ID |
| `GROQ_API_KEY` | `""` | Optional temporary developer cloud fallback key (or set in Settings -> Developer AI key, stored in Android Keystore) |

**No Cloudflare API keys or secrets are embedded in the repository.**

---

## On-Device AI Model Setup (Gemma 4 E2B)

1. **Pre-staged via `adb` (optional for development):**
   ```powershell
   adb push gemma-4-E2B-it.litertlm /sdcard/Android/data/com.smoothoperator.testpilot/files/models/
   ```
   On startup or Step 2 of 2 (`AiModelSetupScreen`), TestPilot checks `<app external files dir>/models/gemma-4-E2B-it.litertlm`. If present and its byte length matches `sizeBytes` (`2481831936`), the download is skipped, the model is loaded via `LocalLlmManager`, and the screen shows **Model ready**.
2. **In-app download from manifest:**
   - Fetches `MODEL_MANIFEST_URL` without requiring login.
   - Verifies free storage `>= minFreeStorageBytes` (`4294967296` bytes / 4 GB); blocks download with `"Need at least 4 GB free"` if insufficient.
   - Streams `.part` inside `ModelDownloadService` (`foregroundServiceType="dataSync"`) with HTTP `Range` pause/resume and ongoing progress notification.
   - Verifies SHA-256 against the manifest hash; deletes corrupted files on mismatch with a **Retry** option and never loads unverified files.
3. **Automatic connection to Planner & Execution:**
   - Once verified and loaded, `AiPlannerController` (`OnDeviceAiProvider`) and `TestExecutionController` (`CompositeAiService`) automatically use the staged model—no manual file selection required.
   - If offline or no model is staged, TestPilot operates in **rules-only mode**.

---

## Building & Running Checks

### Prerequisites
- Flutter SDK (Dart `^3.13.2`)
- Android SDK (`minSdk 30`), JDK 17

### Commands

```powershell
# Install Dart dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run all unit & widget tests
flutter test

# Verify Android Kotlin compilation
cd android
.\gradlew.bat compileDebugKotlin
cd ..

# Build or run on a connected Android 11+ device
flutter run
```

---

## Related Documentation

- [TestPilot_Unified_Implementation_Master_Plan.md](TestPilot_Unified_Implementation_Master_Plan.md) — End-to-end engineering plan
- [TestPilot_Engine_and_AI_Design.md](TestPilot_Engine_and_AI_Design.md) — Autonomous testing loop, safety, and Gemma 4 E2B design
- [TestPilot_Backend_PRD.md](TestPilot_Backend_PRD.md) — Backend API, auth, sync, and public manifest specification
- [docs/NATIVE_BRIDGE_CONTRACT.md](docs/NATIVE_BRIDGE_CONTRACT.md) — Platform channel schemas (`testpilot/native` & `testpilot/events`)
- [docs/TESTING_GUIDE.md](docs/TESTING_GUIDE.md) — Testing & device verification guide
