# TestPilot Day-1 Feasibility Spikes (`docs/spikes.md`)

**Status:** Pending physical Android device connection (no emulator per project policy).  
**Target Device:** _Pending (connect physical Android 11+ phone via USB debugging)_

| # | Spike | Target | Status | Measured Result / Notes |
|---|---|---|---|---|
| **S1** | Can AccessibilityService see Flutter app (`BuggyShop`) without TalkBack? | `BuggyShop` | Pending device | Verify clickable/editable nodes appear; fallback `ensureSemantics()` |
| **S2** | Does Dart test loop survive 400 steps in background? | Background + ForegroundService | Pending device | Verify cached `FlutterEngine` survival over 20 min |
| **S3** | `ACTION_SET_TEXT` / `ACTION_CLICK` reliability (Flutter, Compose, Views) | ≥ 98% success | Pending device | Test node actions + gesture fallback |
| **S4** | On-device model (Gemma 4 E2B via `flutter_gemma`) | JSON ≥ 95%, p50 ≤ 2.5s | Pending device | Record actual hardware backend (GPU/CPU/NPU) and thermal behavior |
| **S5** | `takeScreenshot` interval & MediaProjection Android 14+ recording + trim | 20 screenshots + 2 min MP4 | Pending device | Measure minimum screenshot interval and `MediaExtractor` trim |
| **S6** | Crash / ANR dialog detection on target device | Real crash in `BuggyShop` | Pending device | Capture exact system dialog text & package name |
| **S7** | Keep-alive on OEM OS (iQOO/vivo Funtouch/OriginOS) | Unrestricted battery + Autostart | Pending device | Document exact OEM settings behavior |
| **S8** | Logcat access (`READ_LOGS` via adb) | `FATAL EXCEPTION` / `E/flutter` | Pending device | Verify stack trace streaming for target PID |
