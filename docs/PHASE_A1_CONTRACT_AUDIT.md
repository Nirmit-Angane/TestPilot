# TestPilot — Phase A1 Contract Audit & Reconciliation

**Date:** 2026-12-19  
**Scope:** Reconcile the existing Kotlin (`NativeBridgeHandler.kt`), Dart (`ChannelConstants` + `NativeBridgeService`), and `docs/NATIVE_BRIDGE_CONTRACT.md` against:
- `TestPilot_Unified_Implementation_Master_Plan.md`
- `TestPilot_Engine_and_AI_Design.md`
- `TestPilot_Backend_PRD.md`

---

## 1. Executive Summary

| Area | Current State | Target State (Phase A–G) |
|---|---|---|
| **MethodChannel** | `testpilot/native` registered in `NativeBridgeHandler.kt` | Keep `testpilot/native` |
| **EventChannel** | `testpilot/events` registered in `NativeBridgeHandler.kt` (no events emitted yet) | Keep `testpilot/events`; emit typed events (`screen_changed`, `window_changed`, `foreground_changed`, `action_result`, `crash_detected`, `anr_detected`, `flutter_error`, `recording_status`, `session_status`) |
| **Implemented Kotlin Methods** | 1 (`deviceInfo`) | Incremental vertical slice starting with `isServiceEnabled`, `openAccessibilitySettings`, `launchApp`, `setTarget`, `getScreen`, `performAction`, `tapAt` |
| **Unimplemented Kotlin Stubs** | 12 Phase-0 names explicitly return `result.notImplemented()`; 7 newer QA names fall through to `else -> result.notImplemented()` | Implement per Phase A2–D1 |
| **Dart `NativeBridgeService`** | `deviceInfo` & `inspectApk` invoke `_invokeMap`; 18 other methods call `_invokeUnimplemented` (always throw `NativeBridgeException` even if Kotlin succeeds) | Switch each method from `_invokeUnimplemented` to real typed `_invokeMap` / `_invokeBool` / `_invokeVoid` as Kotlin implements it |
| **AndroidManifest.xml** | Basic launcher activity only, `minSdk = 30`, no services or permissions declared yet | Add `TestPilotAccessibilityService`, `accessibility_service_config.xml`, `SessionForegroundService`, `RecorderService`, and scoped permissions only when each slice is built |

---

## 2. Method-by-Method Contract Matrix (`testpilot/native`)

| # | Method Name | Dart (`NativeBridgeService`) | Kotlin (`NativeBridgeHandler.kt`) | Engine / Master Plan Alignment | Contract Gap / Action Needed |
|---|---|---|---|---|---|
| 1 | `deviceInfo` | Implemented (`_invokeMap` -> `NativeDeviceInfo`) | Implemented (`model`, `manufacturer`, `brand`, `androidVersion`, `sdkInt`, `channel`) | Matches Phase 0 & Engine §4.9 (`manufacturer` for KeepAlive) | None; canonical fixture in `docs/contracts/device_info_v1.json` |
| 2 | `isServiceEnabled` | `_invokeUnimplemented<bool>` | Returns `notImplemented()` | Engine §4.9 / Master Plan Phase A2 | Implement Kotlin `AccessibilityManager` check; return `Boolean` (or `{enabled: bool}` — standardize on `bool` to match Dart) |
| 3 | `openAccessibilitySettings` | `_invokeUnimplemented<void>` | Returns `notImplemented()` | Engine §4.1 / Master Plan Phase A2 | Launch `Settings.ACTION_ACCESSIBILITY_SETTINGS` intent |
| 4 | `listInstalledApps` | `_invokeUnimplemented<List<Map>>` | Returns `notImplemented()` | Engine §4.1 `AppLauncher` | Return `List<Map>` with `packageName`, `appName`, `versionName`, `versionCode`, `isSystemApp` (requires `QUERY_ALL_PACKAGES` when enabled) |
| 5 | `launchApp` | `_invokeUnimplemented<void>` (`{packageName}`) | Returns `notImplemented()` | Engine §4.1 / Phase A2 | Launch via `PackageManager.getLaunchIntentForPackage(packageName)`; throw `PlatformException` if missing |
| 6 | `setTarget` | `_invokeUnimplemented<void>` (`{packageName}`) | Returns `notImplemented()` | Engine §4.2 (`setTarget(null)` idles service) | Accept nullable `packageName`; update `TestPilotAccessibilityService` target filter |
| 7 | `getScreen` | `_invokeUnimplemented<Map>` | Returns `notImplemented()` | Engine §4.3 (`signature`, `elements`, `imeVisible`, `imeTop`, `secure`, `packageName`, `activityName`) | Standardize snapshot JSON in `docs/contracts/screen_snapshot_v1.json` |
| 8 | `performAction` | `_invokeUnimplemented<bool>` (`actionPayload`) | Returns `notImplemented()` | Engine §4.4 returns `{ok, error?, durationMs}` | **MISMATCH:** Dart returns `bool`, Engine §4.4 expects `{ok, error?, durationMs}` (`action_result_v1.json`). Update Dart signature in Phase A2/B1. |
| 9 | `tapAt` | `_invokeUnimplemented<bool>` (`{x, y}`) | Returns `notImplemented()` | Engine §4.4 gesture fallback | Return `{ok, error?, durationMs}` or `bool` consistently with `performAction` |
| 10 | `globalAction` | `_invokeUnimplemented<bool>` (`{actionCode}`) | Returns `notImplemented()` | Engine §4.4 `performGlobalAction` | Map `BACK=1`, `HOME=2`, `RECENTS=3` |
| 11 | `waitForIdle` | `_invokeUnimplemented<bool>` (`{timeoutMs}`) | Returns `notImplemented()` | Engine §2.2 Settle phase (≤ 1s, max 5s) | Wait for window content settle on Kotlin side |
| 12 | `startRecording` | `_invokeUnimplemented<void>` (`{outputPath?}`) | Returns `notImplemented()` | Engine §4.5 MediaProjection + Android 14 rules | Needs `ActivityResult` consent flow + `RecorderService` foreground service |
| 13 | `stopRecording` | `_invokeUnimplemented<String?>` | Returns `notImplemented()` | Engine §4.5 | Return recorded `.mp4` path |
| 14 | `inspectApk` | Implemented (`_invokeMap` -> `ApkMetadata`) | Missing (`else -> notImplemented()`) | QA Module A | Implement `PackageManager.getPackageArchiveInfo` in Kotlin (`docs/contracts/inspect_apk_v1.json`) |
| 15 | `isAppInstalled` | `_invokeUnimplemented<bool>` (`{packageName}`) | Missing (`else -> notImplemented()`) | QA Module A | Implement `PackageManager.getPackageInfo` check |
| 16 | `installApk` | `_invokeUnimplemented<void>` (`{filePath}`) | Missing (`else -> notImplemented()`) | QA Module A | Trigger `ACTION_INSTALL_PACKAGE` / `FileProvider` intent (user-approved) |
| 17 | `checkRecordingPermission` | `_invokeUnimplemented<bool>` | Missing (`else -> notImplemented()`) | QA Module D | Check whether active `MediaProjection` consent token exists for current session |
| 18 | `captureScreenshot` | `_invokeUnimplemented<String?>` | Missing (`else -> notImplemented()`) | Engine §4.5 `takeScreenshot` (API 30+) | Capture via `AccessibilityService.takeScreenshot`, compress JPEG ≤ 720px, return file path or `secure: true` error |
| 19 | `startTestSession` | `_invokeUnimplemented<void>` (`config`) | Missing (`else -> notImplemented()`) | Engine §4.8 `SessionForegroundService` | Start foreground service + overlay bubble + set target package |
| 20 | `stopTestSession` | `_invokeUnimplemented<void>` (`{sessionId}`) | Missing (`else -> notImplemented()`) | Engine §4.7/§4.8 | Stop overlay, foreground service, `setTarget(null)`, emit `session_status: stopped` |

### Additional Native Capabilities Required by Engine Design (Not Yet in `ChannelConstants`)
1. `trimClip` (`{videoPath, startMs, endMs, outputPath}`) — Engine §4.5 (`MediaExtractor` + `MediaMuxer`, since FFmpegKit is retired).
2. `openKeepAliveSettings` / `getDeviceKeepAliveStatus` — Engine §4.9 (iQOO/vivo Battery Unrestricted & Autostart guidance).
3. `setRotation` / `restoreRotation` — Engine §4.4 (Phase D2+ / optional).

---

## 3. Contract Mismatches Found

1. **Dart `_invokeUnimplemented` guard:** 18 methods in `NativeBridgeService` currently call `_invokeUnimplemented<T>()`, which throws `NativeBridgeException(code: 'not_implemented')` even if Kotlin returns a real value. Each method must be migrated to a real invocation helper as its Kotlin counterpart is implemented.
2. **`performAction` return payload:** `NativeBridgeService.performAction` currently declares `Future<bool>`, whereas Engine Design §4.4 specifies `{ok: bool, error?: String, durationMs: int}`. Standardize on a typed `ActionResult` model (`action_result_v1.json`) in Phase A2/B1.
3. **`getScreen` schema:** `docs/NATIVE_BRIDGE_CONTRACT.md` only states `Map<String, dynamic>`. Engine §4.3 & §5.1 require `packageName`, `activityName`, `imeVisible`, `imeTop`, `secure`, `screenWidth`, `screenHeight`, and `nodes[]` (`nodeId`, `className`, `resId`, `text`, `contentDesc`, `hint`, `bounds`, `clickable`, `longClickable`, `editable`, `checkable`, `checked`, `scrollable`, `focused`, `enabled`, `visible`).
4. **7 QA methods missing from `NativeBridgeHandler.kt`:** `inspectApk`, `isAppInstalled`, `installApk`, `checkRecordingPermission`, `captureScreenshot`, `startTestSession`, `stopTestSession` exist in Dart `ChannelConstants` and `docs/NATIVE_BRIDGE_CONTRACT.md` but have no `const val` or `when` branch in `NativeBridgeHandler.kt`.
5. **Model Storage Copy (Backend PRD vs Engine Design):** Backend PRD §12 lists `1.4 GB` (`1503238553` bytes) / `2 GB` free. Engine Design §0 #1 & Master Plan §2.4 establish Gemma 4 E2B is **~2.58 GB** and requires **≥ 4 GB** free storage. Update copy and manifest checks when implementing AI Setup.
6. **BuggyShop Crash Mechanism:** Engine Design §0 #2 warns that Dart exceptions do not crash Flutter apps; BuggyShop's planted crash must invoke a Kotlin exception.

---

## 4. Required Android Manifest & Service Changes (For Phase A2+)

Do **not** add broad permissions prematurely until their vertical slice is active:

- **Phase A2 (Accessibility Vertical Slice):**
  - Add `android/app/src/main/res/xml/accessibility_service_config.xml` (`canRetrieveWindowContent="true"`, `canPerformGestures="true"`, `canTakeScreenshot="true"`, `flagReportViewIds|flagRetrieveInteractiveWindows|flagIncludeNotImportantViews`, no hardcoded `packageNames`).
  - Register `TestPilotAccessibilityService` in `AndroidManifest.xml` with `BIND_ACCESSIBILITY_SERVICE`.
  - Add `<queries>` or `QUERY_ALL_PACKAGES` only when `launchApp`/`listInstalledApps` requires package visibility on Android 11+.
- **Phase B/C (Foreground Session & Recording):**
  - `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`, `POST_NOTIFICATIONS`.
  - `SessionForegroundService` (`specialUse`) and `RecorderService` (`mediaProjection`).
  - Cached `FlutterEngine` in `Application` subclass so backgrounding `MainActivity` does not kill the Dart engine.
- **Later Phases (Account Deep Links / GitHub / APK Install):**
  - `INTERNET`, `FileProvider` for `installApk`, deep-link intent filters (`testpilot://reset`, `testpilot://auth/github`).
