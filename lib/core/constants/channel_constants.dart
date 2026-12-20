/// Platform channel identifiers and method names shared with Android Kotlin.
abstract final class ChannelConstants {
  /// Request-response channel for Flutter-to-Kotlin invocations.
  static const String nativeMethodChannel = 'testpilot/native';

  /// Broadcast stream channel for future Kotlin-to-Flutter events.
  static const String nativeEventChannel = 'testpilot/events';

  // Phase 0 smoke test method
  static const String methodDeviceInfo = 'deviceInfo';

  // Phase 1+ native bridge methods (intentionally unimplemented in Phase 0)
  static const String methodIsServiceEnabled = 'isServiceEnabled';
  static const String methodOpenAccessibilitySettings =
      'openAccessibilitySettings';
  static const String methodListInstalledApps = 'listInstalledApps';
  static const String methodLaunchApp = 'launchApp';
  static const String methodSetTarget = 'setTarget';
  static const String methodGetScreen = 'getScreen';
  static const String methodPerformAction = 'performAction';
  static const String methodTapAt = 'tapAt';
  static const String methodGlobalAction = 'globalAction';
  static const String methodWaitForIdle = 'waitForIdle';
  static const String methodStartRecording = 'startRecording';
  static const String methodStopRecording = 'stopRecording';
  static const String methodInspectApk = 'inspectApk';
  static const String methodIsAppInstalled = 'isAppInstalled';
  static const String methodInstallApk = 'installApk';
  static const String methodCheckRecordingPermission =
      'checkRecordingPermission';
  static const String methodCaptureScreenshot = 'captureScreenshot';
  static const String methodStartTestSession = 'startTestSession';
  static const String methodStopTestSession = 'stopTestSession';
  static const String methodTrimClip = 'trimClip';
  static const String methodStartModelDownload = 'startModelDownload';
  static const String methodPauseModelDownload = 'pauseModelDownload';
  static const String methodCancelModelDownload = 'cancelModelDownload';
  static const String methodGetModelDownloadStatus = 'getModelDownloadStatus';
  static const String methodLoadLocalModel = 'loadLocalModel';
  static const String methodUnloadLocalModel = 'unloadLocalModel';
  static const String methodGetLocalModelStatus = 'getLocalModelStatus';
  static const String methodGenerateLocalAiText = 'generateLocalAiText';
}
