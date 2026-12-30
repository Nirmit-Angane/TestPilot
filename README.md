<div align="center">
  <a href="https://github.com/Nirmit-Angane/TestPilot">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/banner-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="./assets/readme/banner-light.svg">
      <img alt="TestPilot — Autonomous Android QA Agent" src="./assets/readme/banner-dark.svg" width="100%">
    </picture>
  </a>

  <br /><br />

  <p>
    <strong>Install your app. The phone tests it by itself.</strong><br />
    Autonomous Android QA testing powered by on-device <strong>Gemma 4 E2B</strong> (LiteRT-LM), deterministic rule fallback, Android <code>AccessibilityService</code>, and synchronized <code>MediaProjection</code> bug capture.
  </p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-Dart_%5E3.13.2-02569B?style=flat&amp;logo=flutter&amp;logoColor=white&amp;labelColor=1E2024" alt="Flutter &amp; Dart" />
    <img src="https://img.shields.io/badge/Android-API_30%2B_(11%2B)-3DBE7A?style=flat&amp;logo=android&amp;logoColor=white&amp;labelColor=1E2024" alt="Android 11+" />
    <img src="https://img.shields.io/badge/On--Device_AI-Gemma_4_E2B-F5C400?style=flat&amp;logo=google&amp;logoColor=17181B&amp;labelColor=1E2024" alt="Gemma 4 E2B" />
    <img src="https://img.shields.io/badge/License-Apache_2.0-6E95FF?style=flat&amp;labelColor=1E2024" alt="Apache 2.0 License" />
    <img src="https://img.shields.io/github/stars/Nirmit-Angane/TestPilot?style=flat&amp;color=F5C400&amp;labelColor=1E2024" alt="GitHub Stars" />
  </p>

  <p>
    <a href="#-preview">Preview</a> •
    <a href="#-feature-showcase">Showcase</a> •
    <a href="#-key-capabilities">Capabilities</a> •
    <a href="#-system-architecture">Architecture</a> •
    <a href="#-quick-start">Quick Start</a> •
    <a href="#-on-device-ai-model-setup">AI Setup</a> •
    <a href="#-project-structure">Structure</a>
  </p>
</div>

---

## ⚡ Try It in 2 Minutes

1. **Install the APK** (needs Android 11 or newer). Pick the file for your phone:
   - `app-arm64-v8a-release.apk`: most phones.
   - `app-armeabi-v7a-release.apk`: old 32-bit phones. The on-device AI does not run on these.

   If Play Protect blocks the app, turn on USB debugging and install from a computer: `adb install app-arm64-v8a-release.apk`.
2. **Continue without an account** — accounts are optional, and all testing, SQLite persistence, and reports run locally on the phone.
3. **Grant permissions (Step 1 of 2):** enable **TestPilot Accessibility Service** (and allow screen recording when prompted for bug video clips).
4. **AI Model Setup (Step 2 of 2):** download **Gemma 4 E2B** (~2.5 GB, requires `>= 4 GB` free) from the public R2 manifest (`https://pub-0e006ef62eec4536a8a0a27dce517ace.r2.dev/manifest.json`), pre-stage via `adb push`, or tap **Continue in rules-only mode**.
5. **Run a test:** tap **New test**, pick `BuggyShop` (`demo/buggyshop/`) or import an `.apk` file (`PackageManager` metadata inspection + optional system installer launch), optionally add a test account, and tap **Start test**.

> **Honest AI & Privacy Summary:** Deterministic rules (`RuleBasedExplorer`) drive most exploration steps. The on-device **Gemma 4 E2B** model (via LiteRT-LM on **GPU** or **CPU** — NPU is not claimed unless measured) plans scenarios and assists when rules finish or hit empty screens. By default, nothing leaves the phone; optional cloud AI backup (toggleable in **Settings**) never sends screenshots and masks passwords/tokens via `CredentialMasker`. Backend API (`https://test-pilot-backend.vercel.app/v1`) is used only for optional account login/settings sync.

---

## 📱 Preview

TestPilot turns any Android 11+ device into an autonomous QA lab—inspecting APKs, driving real UI flows without external PC tethering, catching crashes and accessibility faults, and packaging reproducible evidence.

<div align="center">
  <img src="./assets/readme/showcase_hero.png" alt="TestPilot End-to-End Autonomous Mobile Workflow" width="100%" />
</div>

---

## ✨ Feature Showcase

Designed with TestPilot's **Dark Crash-Test Lab** UI system (`#17181B` graphite surfaces, `#F5C400` high-visibility safety yellow, and severity-coded diagnostics):

<div align="center">
  <table width="100%">
    <tr>
      <td width="50%" valign="top" align="center">
        <img src="./assets/readme/card_setup.png" alt="Guided Test Configuration &amp; SafetyGuard" width="100%" />
      </td>
      <td width="50%" valign="top" align="center">
        <img src="./assets/readme/card_overlay.png" alt="Floating Live Overlay &amp; Foreground Service" width="100%" />
      </td>
    </tr>
    <tr>
      <td width="50%" valign="top" align="center">
        <img src="./assets/readme/card_evidence.png" alt="Video Replay &amp; Crash Evidence" width="100%" />
      </td>
      <td width="50%" valign="top" align="center">
        <img src="./assets/readme/card_screenmap.png" alt="Screen Coverage &amp; State Map" width="100%" />
      </td>
    </tr>
  </table>
</div>

---

## 🚀 Key Capabilities

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🔍 APK &amp; Installed App Inspection</h3>
      <p>Import standalone <code>.apk</code> files or select any launchable app installed on the device. Extracts real package metadata (<code>appName</code>, <code>packageName</code>, <code>versionName</code>, <code>versionCode</code>, <code>minSdk</code>) natively via Android <code>PackageManager</code> (<code>ApkInspector.kt</code>).</p>
    </td>
    <td width="50%" valign="top">
      <h3>🧠 On-Device Gemma 4 E2B + Rule Fallback</h3>
      <p>Runs local inference via <code>com.google.ai.edge.litertlm:litertlm-android</code> (<code>LocalLlmManager.kt</code>, GPU → CPU fallback). Supports optional Keystore-backed <code>GroqAiProvider</code> fallback and always works <strong>100% offline</strong> with deterministic <code>RuleBasedPlanner</code> &amp; <code>RuleBasedExplorer</code>.</p>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🤖 Autonomous Exploration &amp; SafetyGuard</h3>
      <p><code>SessionLoop</code> drives <code>PerceptionEngine</code>, <code>ActionRunner</code> (<code>TestPilotAccessibilityService</code>), and fault oracles (<code>CrashOracle</code>, <code>A11yOracle</code>, <code>StuckOracle</code>). <code>OutputValidator</code> enforces strict JSON plans, <code>CredentialMasker</code> redacts secrets, and <code>SafetyGuard</code> blocks payments, deletions, or OTP/CAPTCHA bypass.</p>
    </td>
    <td width="50%" valign="top">
      <h3>🎬 Video Clips, Reports &amp; Optional Sync</h3>
      <p><code>SessionForegroundService</code> keeps tests alive in background while <code>RecorderService</code> (<code>MediaProjection</code>), <code>ClipTrimmer</code>, and <code>LogcatReader</code> capture MP4 bug clips and crash logs. Exports Markdown &amp; PDF reports from local SQLite (<code>sqflite</code>), with optional Auth &amp; <code>SettingsSyncService</code>.</p>
    </td>
  </tr>
</table>

---

## 🏗️ System Architecture

TestPilot separates high-level autonomous planning and UI state management in **Flutter / GetX** from real-time OS control, media capture, and LiteRT-LM inference in **Native Android Kotlin** over typed platform channels.

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/architecture-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./assets/readme/architecture-light.svg">
    <img alt="TestPilot Hybrid Flutter &amp; Kotlin System Architecture" src="./assets/readme/architecture-dark.svg" width="100%">
  </picture>
</div>

<br />

| Layer | Technologies | Role in TestPilot |
| :--- | :--- | :--- |
| **App &amp; State** | Flutter (Dart `^3.13.2`), `get` (`^4.7.3`) | Feature modules, reactive GetX bindings, dark crash-test theme |
| **On-Device AI** | `litertlm-android:0.21.0` (Gemma 4 E2B `.litertlm`) | Local test scenario planning &amp; autonomous action selection |
| **Native Automation** | Kotlin 2.4.0, AGP 9.1.0, Android `minSdk 30` (Java 17) | `AccessibilityService`, `MediaProjection`, `ClipTrimmer`, floating overlay, FGS |
| **Local Persistence** | `sqflite`, `flutter_secure_storage`, `shared_preferences` | Session history, step timelines, bugs, encrypted keys &amp; credentials |
| **Media &amp; Export** | `video_player`, `pdf`, `printing`, `flutter_markdown` | Trimmed MP4 evidence replay, Markdown &amp; printable PDF QA reports |
| **Networking &amp; Auth** | `dio`, `crypto`, `google_sign_in`, `app_links` | Public R2 manifest fetch, HTTP `Range` downloads, SHA-256, optional JWT sync |

---

## ⚡ Quick Start

### Prerequisites

- **Flutter SDK** (Dart `^3.13.2`)
- **Android SDK** (`minSdk 30` / Android 11+) &amp; **JDK 17**
- Physical or virtual Android 11+ device for live Accessibility &amp; MediaProjection testing

### Build &amp; Run Checks

```powershell
# 1. Install Dart & Flutter dependencies
flutter pub get

# 2. Run static analysis
flutter analyze

# 3. Run unit & widget tests
flutter test

# 4. Verify native Android Kotlin compilation
cd android
.\gradlew.bat compileDebugKotlin
cd ..

# 5. Launch on a connected Android 11+ device
flutter run
```

### Configuration Flags (`--dart-define`)

All public configuration is declared in [`lib/core/config/env.dart`](./lib/core/config/env.dart). No secrets or cloud API keys are embedded in the repository.

| Flag | Default | Purpose |
| :--- | :--- | :--- |
| `API_BASE` | `https://test-pilot-backend.vercel.app/v1` | Backend base URL for optional auth &amp; settings sync |
| `MODEL_MANIFEST_URL` | `https://pub-0e006ef62eec4536a8a0a27dce517ace.r2.dev/manifest.json` | Public unauthenticated Cloudflare R2 manifest for Gemma 4 E2B |
| `GOOGLE_WEB_CLIENT_ID` | `""` | Public Google OAuth Web Client ID |
| `GROQ_API_KEY` | `""` | Optional developer cloud fallback key (or configured in Settings → Android Keystore) |

---

## 🤖 On-Device AI Model Setup

TestPilot runs **Gemma 4 E2B** (`gemma-4-E2B-it.litertlm`, ~2.5 GB) locally on-device—no account login is required for model setup or autonomous testing.

> [!TIP]
> You can either download the model directly inside the app (**Step 2 of 2: AI Setup**) with **Pause/Resume** and **SHA-256 verification**, or pre-stage it over `adb` for rapid development iteration.

<details>
<summary><strong>Model Pre-Staging, Preflight &amp; Verification Pipeline</strong></summary>

1. **Pre-stage via `adb` (optional for development):**
   ```powershell
   adb push gemma-4-E2B-it.litertlm /sdcard/Android/data/com.smoothoperator.testpilot/files/models/
   ```
   On startup or `AiModelSetupScreen`, `ModelManagerService` checks `<app external files dir>/models/gemma-4-E2B-it.litertlm`. If present and its size matches `expectedSizeBytes` (`2481831936`), the download is skipped, `LocalLlmManager` loads the model, and the UI displays **Model ready**.

2. **In-app resilient download (`ModelDownloadService.kt`):**
   - Fetches `MODEL_MANIFEST_URL` unauthenticated.
   - Enforces free storage preflight (`>= 4294967296` bytes / 4 GB); blocks with `"Need at least 4 GB free"` if insufficient.
   - Streams `.part` inside an Android `dataSync` Foreground Service with HTTP `Range` pause/resume and ongoing notification progress.
   - Verifies **SHA-256** against the manifest hash; deletes corrupted files on mismatch and never loads unverified binaries.

3. **Automatic Engine Binding &amp; Offline Fallback:**
   - Once loaded, `AiPlannerController` (`OnDeviceAiProvider`) and `TestExecutionController` (`CompositeAiService`) bind to the local model automatically.
   - If offline or no model is staged, TestPilot seamlessly operates in deterministic **rules-only mode**.

</details>

---

## 📂 Project Structure

```text
TestPilot/
├── lib/
│   ├── main.dart                                 # App entrypoint & initialization
│   ├── app/                                      # GetMaterialApp root, dark theme, DI & routes
│   ├── core/
│   │   ├── config/env.dart                       # Compile-time --dart-define configuration
│   │   ├── database/testpilot_database.dart      # SQLite schema & local persistence
│   │   ├── network/                              # ApiClient (JWT single-flight refresh) & errors
│   │   ├── services/                             # NativeBridge, PublicApi, Auth, Storage, State
│   │   └── theme/                                # Crash-test lab design tokens (#F5C400 + graphite)
│   ├── engine/
│   │   ├── session_loop.dart                     # Autonomous perceive-plan-act-verify loop
│   │   ├── ai/                                   # AiService, RuleBasedAiService, CompositeAiService
│   │   ├── explorer/                             # RuleBasedExplorer & InputFactory
│   │   ├── perception/                           # PerceptionEngine & ScreenSnapshot
│   │   ├── actions/                              # Validated ActionRunner dispatch
│   │   ├── oracles/                              # CrashOracle, A11yOracle, StuckOracle
│   │   └── safety/                               # CredentialMasker & redaction rules
│   └── features/                                 # Splash, Auth, Permissions, AI Setup, APK Manager,
│                                                 # Test Config, AI Planner, Live Monitor, Overlay,
│                                                 # Results, Bug Replay, Reports & GitHub Filing
├── android/app/src/main/kotlin/com/smoothoperator/testpilot/
│   ├── MainActivity.kt                           # Platform channels & MediaProjection flow
│   ├── NativeBridgeHandler.kt                    # MethodChannel & EventChannel router
│   ├── LocalLlmManager.kt                        # LiteRT-LM engine (GPU -> CPU fallback)
│   ├── ModelDownloadService.kt                   # Foreground Service (HTTP Range + SHA-256)
│   ├── TestPilotAccessibilityService.kt          # UI tree serialization & gesture dispatch
│   ├── SessionForegroundService.kt               # Persistent session keep-alive FGS
│   ├── RecorderService.kt & ClipTrimmer.kt       # MediaProjection capture & MP4 trimming
│   ├── ApkInspector.kt                           # PackageManager & APK metadata reader
│   ├── OverlayController.kt                      # Floating telemetry pill & controls
│   └── LogcatReader.kt                           # Crash & runtime log collection
└── test/                                         # Unit and widget test suites
```

### Related Engineering Specifications

- [Unified Implementation Master Plan](./TestPilot_Unified_Implementation_Master_Plan.md) — End-to-end architecture and rollout plan
- [Engine &amp; AI Design](./TestPilot_Engine_and_AI_Design.md) — Autonomous testing loop, safety guardrails, and Gemma 4 E2B design
- [Backend PRD](./TestPilot_Backend_PRD.md) — Backend API, auth, settings sync, and public manifest specification
- [Apache License 2.0](./LICENSE) — Open-source licensing terms

---

<div align="center">
  <a href="https://github.com/Nirmit-Angane/TestPilot">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/footer-dark.svg">
      <source media="(prefers-color-scheme: light)" srcset="./assets/readme/footer-light.svg">
      <img alt="Built for Autonomous Mobile QA — Star on GitHub" src="./assets/readme/footer-dark.svg" width="100%">
    </picture>
  </a>
</div>
