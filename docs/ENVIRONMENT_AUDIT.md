# Environment Audit Report — TestPilot Phase 0

**Workspace:** `c:\Users\msi user\Documents\Github_Project\TestPilot`
**Audit Date:** 2026-12-19

---

## 1. Host System

| Component | Detected State / Version | Notes |
|---|---|---|
| Operating System | Microsoft Windows 11 Home Single Language, Version `10.0.26300` (26H2), Build `26300`, 64-bit | Supported (`flutter doctor` Windows check passes) |
| Disk Space (`C:\`) | `134.87 GB` free (`341.21 GB` used) | Sufficient for Android SDK platforms, emulator images, and Gradle caches |
| Disk Space (`D:\`) | `14.13 GB` free (`0.47 GB` used) | Secondary volume |
| Virtualization Acceleration | `WHPX(10.0.26300)` installed and usable | Verified via `emulator-check.exe accel` (`exit code 0`) |

---

## 2. Installed Developer Toolchains

| Component | Status | Version & Location |
|---|---|---|
| Git | Installed & on Machine `PATH` | `git version 2.55.0.windows.5` (`C:\Program Files\Git\cmd\git.exe`); `user.name=Nirmit-Angane`, `user.email=broispro995@gmail.com` |
| Flutter SDK | Installed & on User `PATH` | `Flutter 3.47.2` (`channel stable`) at `C:\flutter` (`C:\flutter\bin\flutter.bat`); newer stable update available on upstream remote, existing SDK retained |
| Dart SDK | Installed (bundled with Flutter) | `Dart SDK version: 3.13.2 (stable)` (`windows_x64`) at `C:\flutter\bin\dart.bat` |
| DevTools | Bundled with Flutter | `DevTools 2.60.0` |
| Java / JDK | Installed & configured | OpenJDK `17.0.20.1` (`2026-08-18 LTS`, `Microsoft-14940689`) at `C:\Program Files\Microsoft\jdk-17.0.20.101-hotspot` (`JAVA_HOME` + Machine `PATH` + Flutter `jdk-dir`) |
| Android Studio | Installed | `Android Studio` `2026.1.3` (build `AI-261.26222.65.2613.16025427`) at `C:\Program Files\Android\Android Studio` |
| Android Studio Bundled JBR | Installed | `OpenJDK 25.0.2` (`build 25.0.2+-15348964-b329.117`) at `C:\Program Files\Android\Android Studio\jbr` |
| VS Code & Extensions | Installed | `C:\Users\msi user\AppData\Local\Programs\Microsoft VS Code\bin\code.cmd` with `dart-code.dart-code@3.144.0` and `dart-code.flutter@3.144.0` |

---

## 3. Android SDK & Device Findings (Initial Audit vs. Actions Taken)

### Two Existing Android SDK Directories Detected

1. **Primary Active SDK (`C:\Android\Sdk`):** Configured in Flutter (`flutter config --android-sdk`) and Android Studio `2026.1.3` (`android.sdk.path.xml`).
   - **Pre-existing packages:** `platforms;android-37.0`, `build-tools;35.0.0`, `build-tools;36.0.0`, `platform-tools` (`adb 1.0.41` / `37.0.1`), `cmdline-tools;22.0` (`android 1.1.17205650`, `sdkmanager`, `avdmanager`), `emulator` (`37.1.11`), `ndk;28.2.13676358`, `cmake;3.22.1`, `sources;android-36`.
2. **Legacy / Secondary SDK (`C:\Users\msi user\AppData\Local\Android\Sdk`):** Referenced by older Android Studio `2025.x` profiles (`platforms;android-36`, `platforms;android-36.1`, `build-tools;36.0.0`, `build-tools;36.1.0`, `cmdline-tools;latest`, `platform-tools`, `emulator`, `sources;android-36`, no `system-images`). Preserved untouched.

### Issues Found During Initial Audit

1. **Missing `ANDROID_HOME` & `PATH` entries:** `ANDROID_HOME` and `ANDROID_SDK_ROOT` were unset, and neither `C:\Android\Sdk\platform-tools` nor `C:\Android\Sdk\cmdline-tools\22.0\bin` was on `PATH` (`adb`, `sdkmanager`, `avdmanager`, `emulator`, and `android` failed to resolve globally).
2. **Unaccepted Android SDK license:** `flutter doctor -v` reported `1 of 8 SDK package license not accepted` (`microxr-sysimage-license`).
3. **Missing `platforms;android-36` in active SDK:** Flutter `3.47.2` defaults to `compileSdk = 36` / `targetSdk = 36`, while `C:\Android\Sdk` only had `platforms;android-37.0`.
4. **No usable physical device or emulator:** `adb devices` showed zero attached physical phones, `C:\Android\Sdk\system-images` did not exist, and the sole existing AVD (`Resizable_Experimental`) failed to load because `system-images\android-37.1\google_apis_ps16k\x86_64` was missing.
5. **Android Studio `2026.1.3` Flutter/Dart plugins:** Not installed in `AndroidStudio2026.1.3\plugins` (retained as-is per user preference; VS Code Flutter/Dart extensions are already installed).
6. **Visual Studio Desktop C++:** `flutter doctor -v` reported `[X] Visual Studio - develop Windows apps`. Not required for Phase 0 because TestPilot targets Android (`--platforms=android`).

---

## 4. Configuration Actions Applied in Phase 0

With user confirmation, the following non-destructive additions were made:

1. **User Environment Variables:**
   - Set User `ANDROID_HOME=C:\Android\Sdk`.
   - Appended `C:\Android\Sdk\platform-tools` and `C:\Android\Sdk\cmdline-tools\22.0\bin` to User `PATH` while preserving all existing User and Machine entries.
2. **Android Licenses:**
   - Accepted all Android SDK licenses via `flutter doctor --android-licenses`.
3. **Active SDK (`C:\Android\Sdk`) Packages:**
   - Installed `platforms;android-36` (`compileSdk 36` / `targetSdk 36` target).
   - Installed `system-images;android-36;google_apis;x86_64` and created a dedicated TestPilot emulator AVD (preserving `Resizable_Experimental` untouched).
4. **Existing Tooling Preserved:**
   - Kept `C:\flutter` (`3.47.2`), `C:\Program Files\Microsoft\jdk-17.0.20.101-hotspot` (`JAVA_HOME` & `jdk-dir`), `C:\Users\msi user\AppData\Local\Android\Sdk`, and Git configuration untouched.
