# TestPilot — Native Bridge Contract (`testpilot/native` & `testpilot/events`)

This document defines the exact Flutter ↔ Kotlin platform channel contract.

---

## 1. MethodChannel: `testpilot/native`

### Implemented in Kotlin
| Method | Arguments | Response |
|---|---|---|
| `deviceInfo` | None | `Map`: `bridgeConnected`, `platform`, `manufacturer`, `model`, `brand`, `device`, `sdkInt`, `release`, `packageName`, `supportedAbis`, `minSdk`, `targetSdk`, `methodChannel`, `eventChannel` |

### Required from Kotlin Team (Flutter wrappers ready, Kotlin returns `notImplemented()` until wired)
| Method | Arguments | Expected Response |
|---|---|---|
| `inspectApk` | `{ "filePath": String }` | `Map`: `filePath`, `fileSizeBytes`, `appName`, `packageName`, `versionName`, `versionCode`, `minSdk`, `isInstalled`, `iconBase64?`, `metadataResolvedNatively: true` |
| `isAppInstalled` | `{ "packageName": String }` | `bool` |
| `installApk` | `{ "filePath": String }` | `void` (launches Android `ACTION_VIEW` / `PackageInstaller` user-approved install prompt) |
| `isServiceEnabled` | None | `bool` |
| `openAccessibilitySettings` | None | `void` |
| `checkRecordingPermission` | None | `bool` |
| `startRecording` | `{ "outputPath"?: String }` | `void` |
| `stopRecording` | None | `String?` (saved `.mp4` path) |
| `captureScreenshot` | None | `String?` (saved `.png` path) |
| `startTestSession` | `{ "sessionId": String, "packageName": String, "objective": String, "maxSteps": int }` | `void` |
| `stopTestSession` | `{ "sessionId": String }` | `void` |
| `listInstalledApps` | None | `List<Map>` |
| `launchApp` | `{ "packageName": String }` | `void` |
| `setTarget` | `{ "packageName": String }` | `void` |
| `getScreen` | None | `Map` (UI hierarchy snapshot) |
| `performAction` | `Map` | `bool` |
| `tapAt` | `{ "x": double, "y": double }` | `bool` |
| `globalAction` | `{ "actionCode": int }` | `bool` |
| `waitForIdle` | `{ "timeoutMs": int }` | `bool` |

---

## 2. EventChannel: `testpilot/events`

Events pushed from Kotlin as `Map<String, Any?>`:

```json
{
  "type": "session_started | screen_changed | window_changed | foreground_app_changed | action_result | crash_detected | anr_detected | recording_status | session_completed",
  "timestampMs": 1766130000000,
  "sessionId": "sess_123",
  "screenName": "Create account",
  "packageName": "com.example.buggyshop",
  "action": "Tap Continue",
  "message": "Optional diagnostic or crash message",
  "screenshotPath": "/data/user/0/com.smoothoperator.testpilot/files/step_23.png",
  "success": true,
  "recording": true
}
```
