# TestPilot — Project Architecture (Phase 0 Foundation)

## 1. Architectural Split: Flutter vs. Kotlin

TestPilot separates product presentation and orchestration from Android OS automation:

| Responsibility | Layer | Technology |
|---|---|---|
| Product UI, configuration screens, state, navigation, report presentation | Cross-platform UI & app logic | Flutter + Dart + GetX |
| Local persistence, preferences, secure credential storage, file paths | Data / core services | `sqflite`, `shared_preferences`, `flutter_secure_storage`, `path_provider` |
| System-level Android automation (`AccessibilityService`, gestures, app launching, screen inspection, MediaProjection recording) | Native platform layer | Kotlin (`com.smoothoperator.testpilot`) |
| Flutter ↔ Kotlin communication | Platform channels | `MethodChannel` (`testpilot/native`) & `EventChannel` (`testpilot/events`) |

No Android system capabilities are approximated with pure-Flutter workarounds.

---

## 2. Directory Structure

```text
testpilot/
├── android/app/src/main/kotlin/com/smoothoperator/testpilot/
│   ├── MainActivity.kt              # Registers MethodChannel & EventChannel
│   └── NativeBridgeHandler.kt       # Phase 0 deviceInfo + explicit notImplemented stubs
├── lib/
│   ├── main.dart                    # Application entry point
│   ├── app/
│   │   ├── app.dart                 # GetMaterialApp, dark theme, routing
│   │   ├── bindings/initial_binding.dart
│   │   └── routes/                  # AppRoutes + AppPages
│   ├── core/
│   │   ├── constants/               # AppConstants + ChannelConstants
│   │   ├── models/                  # NativeDeviceInfo
│   │   ├── services/                # NativeBridgeService + StorageService
│   │   ├── theme/                   # AppTheme, AppColors, AppTypography
│   │   └── utils/                   # Reserved for shared helpers
│   ├── data/                        # Reserved for SQLite providers, models, repositories
│   ├── modules/
│   │   ├── home/                    # Phase 0 foundation screen (binding, controller, view)
│   │   ├── app_picker/              # Reserved for Phase 1+
│   │   ├── setup/                   # Reserved for Phase 1+
│   │   ├── live_testing/            # Reserved for Phase 1+
│   │   ├── reports/                 # Reserved for Phase 1+
│   │   └── settings/                # Reserved for Phase 1+
│   └── engine/                      # Reserved for perception, explorer, safety, actions,
│                                    # ai, login, oracles, evidence, replay
├── test/                            # Unit and widget tests
├── assets/                          # Reserved icons, images, animations
└── docs/                            # Phase 0 engineering documentation
```

---

## 3. GetX State, DI & Routing

- **Dependency Injection (`InitialBinding` & `HomeBinding`):**
  - `InitialBinding` registers permanent `GetxService` singletons (`NativeBridgeService`, `StorageService`) during app startup.
  - Feature modules (`HomeBinding`) lazily bind feature controllers (`HomeController`) using constructor-injected services for straightforward unit testing.
- **Navigation (`AppRoutes` / `AppPages`):**
  - `GetMaterialApp` uses centralized named routes so future modules (`app_picker`, `setup`, `live_testing`, `reports`, `settings`) plug in without rewriting navigation.
- **Reactive State (`HomeController`):**
  - Exposes `Rx` state (`isLoading`, `bridgeConnected`, `nativeDeviceInfo`, `bridgeError`, `storageSummary`, `deviceSummary`) observed via `Obx` in `HomeView`.

---

## 4. Native Bridge Design (`testpilot/native` & `testpilot/events`)

### Channels

- **`MethodChannel('testpilot/native')`:** Request/response operations from Dart to Kotlin.
- **`EventChannel('testpilot/events')`:** Broadcast event stream reserved for Accessibility/lifecycle telemetry in later phases.

### Phase 0 Contract

- **Implemented:** `deviceInfo` returns live Android `Build` metadata, `ApplicationInfo` `minSdk`/`targetSdk`, package name, supported ABIs, and channel confirmation (`bridgeConnected: true`).
- **Reserved (explicitly `result.notImplemented()` in Kotlin and `NativeBridgeException` in Dart):**
  - `isServiceEnabled`
  - `openAccessibilitySettings`
  - `listInstalledApps`
  - `launchApp`
  - `setTarget`
  - `getScreen`
  - `performAction`
  - `tapAt`
  - `globalAction`
  - `waitForIdle`
  - `startRecording`
  - `stopRecording`

No fake success values or dummy Android UI responses are returned by unimplemented methods.

---

## 5. Data Layer & Future AI Engine Integration

- **Data Layer (`lib/data/`):** Will house SQLite DAOs/providers (`sqflite`), run/bug models, and repositories behind `StorageService` when test execution persistence is implemented. Credentials for automated app login tests will use `flutter_secure_storage` backed by Android Keystore.
- **Autonomous Testing Engine (`lib/engine/`):** Folder boundaries are pre-established for `perception` (screen/tree parsing), `explorer` (state graph traversal), `safety` (guardrails), `actions` (dispatching taps/inputs), `ai` (on-device model runtime), `login`, `oracles` (crash/ANR/UI fault detection), `evidence` (screenshots/recordings), and `replay`. All engine modules remain unimplemented in Phase 0.
