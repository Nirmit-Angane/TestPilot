# TestPilot — Testing & Physical Device Guide

## Automated Flutter Checks
```powershell
cd "c:\Users\msi user\Documents\Github_Project\TestPilot\testpilot"
flutter pub get
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --debug
```

## Running on a Physical Android Device (Android 11+ / API 30+)
1. Enable **Developer Options** and **USB Debugging** on the Android phone.
2. Connect via USB and accept the **Allow USB debugging?** prompt.
3. Verify detection and launch:
```powershell
adb devices
flutter devices
flutter run
```
