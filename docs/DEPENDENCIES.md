# Dependencies — TestPilot (Phase 0)

All dependencies were added using `flutter pub add` against Flutter `3.47.2` / Dart `3.13.2` without hardcoding legacy versions.

---

## 1. Runtime Dependencies

| Package | Constraint (`pubspec.yaml`) | Purpose in TestPilot |
|---|---|---|
| `get` | `^4.7.3` | State management (`Rx`/`Obx`), dependency injection (`Bindings`, `GetxService`), and named routing (`GetMaterialApp`, `GetPage`) |
| `sqflite` | `^2.4.8` | Local SQLite database engine for storing test runs, screen graphs, action histories, and bug findings |
| `flutter_secure_storage` | `^11.2.0` | Android Keystore-backed encrypted storage for target-app test credentials and future API/GitHub tokens |
| `path_provider` | `^2.1.7` | Resolving platform application documents and support directories for evidence artifacts and exported reports |
| `device_info_plus` | `^13.3.0` | Inspecting host Android device model, OS release, API level, and physical-vs-emulator status |
| `package_info_plus` | `^10.2.2` | Reading TestPilot application version, build number, and package identifier at runtime |
| `shared_preferences` | `^2.5.6` | Lightweight key-value storage for non-sensitive application preferences |
| `google_fonts` | `^9.0.0` | Loads `Archivo Black`, `DM Sans`, and `JetBrains Mono` typography matching the TestPilot design system |
| `cupertino_icons` | `^1.0.8` | Default Flutter template icon dependency |

---

## 2. Development Dependencies

| Package | Constraint (`pubspec.yaml`) | Purpose |
|---|---|---|
| `flutter_lints` | `^6.0.0` | Recommended Dart & Flutter static analysis lint rules (`analysis_options.yaml`) |
| `flutter_test` | `sdk: flutter` | Widget and unit test framework |

---

## 3. Intentionally Postponed Dependencies (Out of Phase 0 Scope)

The following categories were deliberately excluded in Phase 0 and will be evaluated in their implementation phases:

- **On-device AI / VLM inference** (e.g., local LLM/VLM runtimes, llama/MediaPipe/ExecuTorch bindings)
- **Screen recording / video encoding** (will coordinate with native Android `MediaProjection` in Kotlin)
- **PDF / HTML report generation packages** (e.g., `pdf`, `printing`, `share_plus`)
- **GitHub API / networking packages** (e.g., `dio`, GitHub REST clients for optional issue export)
- **Screenshot / image diffing utilities**
