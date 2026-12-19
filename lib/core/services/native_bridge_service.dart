import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../constants/channel_constants.dart';
import '../models/native_device_info.dart';
import '../models/qa_models.dart';

/// Exception thrown when a native Android platform channel invocation fails
/// or targets a method not yet implemented in the current phase.
class NativeBridgeException implements Exception {
  const NativeBridgeException({
    required this.code,
    required this.message,
    this.methodName,
    this.details,
  });

  /// Machine-readable error code (`not_implemented`, `missing_plugin`, or platform code).
  final String code;

  /// Human-readable diagnostic summary.
  final String message;

  /// Platform channel method that failed, when available.
  final String? methodName;

  /// Optional platform error payload.
  final Object? details;

  /// Whether the native method is intentionally unimplemented or missing.
  bool get isNotImplemented =>
      code == 'not_implemented' || code == 'missing_plugin';

  @override
  String toString() {
    final prefix = methodName != null ? '[$methodName] ' : '';
    return 'NativeBridgeException($code): $prefix$message';
  }
}

/// Bridge service managing Flutter-to-Kotlin platform channel communication.
///
/// Phase 0 implements channel registration and the [deviceInfo] diagnostic smoke
/// test. Accessibility, input injection, app launching, and recording operations
/// are defined with typed signatures for Phase 1+ and explicitly fail with
/// [NativeBridgeException] rather than returning fake results.
class NativeBridgeService extends GetxService {
  NativeBridgeService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel =
           methodChannel ??
           const MethodChannel(ChannelConstants.nativeMethodChannel),
       _eventChannel =
           eventChannel ??
           const EventChannel(ChannelConstants.nativeEventChannel);

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<dynamic>? _eventsStream;

  /// Broadcast stream of native Android events (`testpilot/events`).
  Stream<dynamic> get events =>
      _eventsStream ??= _eventChannel.receiveBroadcastStream();

  /// Typed [NativeEvent] stream parsed from `testpilot/events`.
  Stream<NativeEvent> get nativeEvents =>
      events.map(NativeEvent.fromDynamic);

  /// Queries Kotlin for safe Android device and platform channel metadata.
  Future<NativeDeviceInfo> deviceInfo() async {
    final result = await _invokeMap(ChannelConstants.methodDeviceInfo);
    return NativeDeviceInfo.fromMap(result);
  }

  /// Returns `true` if TestPilot's AccessibilityService is enabled on Android.
  Future<bool> isServiceEnabled() async {
    return _invokeBool(ChannelConstants.methodIsServiceEnabled);
  }

  /// Opens Android's system Accessibility Settings screen.
  Future<void> openAccessibilitySettings() async {
    await _invokeVoid(ChannelConstants.methodOpenAccessibilitySettings);
  }

  /// Lists launchable non-TestPilot applications installed on the device.
  Future<List<Map<String, dynamic>>> listInstalledApps() async {
    final rawList = await _invokeList(ChannelConstants.methodListInstalledApps);
    return rawList.whereType<Map<Object?, Object?>>().map((item) {
      final normalized = <String, dynamic>{};
      item.forEach((Object? key, Object? value) {
        if (key != null) normalized[key.toString()] = value;
      });
      return normalized;
    }).toList();
  }

  /// Launches the target application by [packageName].
  Future<void> launchApp(String packageName) async {
    await _invokeVoid(
      ChannelConstants.methodLaunchApp,
      arguments: <String, Object?>{'packageName': packageName},
    );
  }

  /// Sets the active target package for the AccessibilityService (or `null` to idle).
  Future<void> setTarget(String? packageName) async {
    await _invokeVoid(
      ChannelConstants.methodSetTarget,
      arguments: <String, Object?>{'packageName': packageName},
    );
  }

  /// Captures the current screen hierarchy (`screen_snapshot_v1`) from AccessibilityService.
  Future<Map<String, dynamic>> getScreen() async {
    final map = await _invokeMap(ChannelConstants.methodGetScreen);
    final normalized = <String, dynamic>{};
    map.forEach((Object? key, Object? value) {
      if (key != null) normalized[key.toString()] = value;
    });
    return normalized;
  }

  /// Executes an accessibility action (`action_request_v1`) and returns [ActionResult].
  Future<ActionResult> performAction(Map<String, Object?> actionPayload) async {
    final map = await _invokeMap(
      ChannelConstants.methodPerformAction,
      arguments: actionPayload,
    );
    return ActionResult.fromMap(map);
  }

  /// Dispatches a raw accessibility tap gesture at screen coordinates ([x], [y]).
  Future<bool> tapAt({required double x, required double y}) async {
    return _invokeBool(
      ChannelConstants.methodTapAt,
      arguments: <String, Object?>{'x': x, 'y': y},
    );
  }

  /// Performs a system global action (e.g. Back = 1, Home = 2, Recents = 3).
  Future<bool> globalAction(int actionCode) async {
    return _invokeBool(
      ChannelConstants.methodGlobalAction,
      arguments: <String, Object?>{'actionCode': actionCode},
    );
  }

  /// Waits up to [timeoutMs] for accessibility window events to settle.
  Future<bool> waitForIdle({int timeoutMs = 3000}) async {
    return _invokeBool(
      ChannelConstants.methodWaitForIdle,
      arguments: <String, Object?>{'timeoutMs': timeoutMs},
    );
  }

  /// Phase B/C placeholder — not yet implemented.
  Future<void> startRecording({String? outputPath}) async {
    await _invokeUnimplemented<void>(
      ChannelConstants.methodStartRecording,
      arguments: <String, Object?>{'outputPath': outputPath},
    );
  }

  /// Phase B/C placeholder — not yet implemented.
  Future<String?> stopRecording() async {
    return _invokeUnimplemented<String?>(ChannelConstants.methodStopRecording);
  }

  /// Queries Android `PackageManager` for `.apk` metadata and install state.
  Future<ApkMetadata> inspectApk(String filePath) async {
    final map = await _invokeMap(
      ChannelConstants.methodInspectApk,
      arguments: <String, Object?>{'filePath': filePath},
    );
    final normalized = <String, Object?>{};
    map.forEach((Object? key, Object? value) {
      if (key != null) normalized[key.toString()] = value;
    });
    return ApkMetadata.fromMap(normalized);
  }

  /// Checks whether [packageName] is currently installed on the device.
  Future<bool> isAppInstalled(String packageName) async {
    return _invokeBool(
      ChannelConstants.methodIsAppInstalled,
      arguments: <String, Object?>{'packageName': packageName},
    );
  }

  /// Launches Android's user-approved package installer for [filePath].
  Future<void> installApk(String filePath) async {
    await _invokeVoid(
      ChannelConstants.methodInstallApk,
      arguments: <String, Object?>{'filePath': filePath},
    );
  }

  /// Checks whether MediaProjection screen recording permission is granted.
  Future<bool> checkRecordingPermission() async {
    return _invokeUnimplemented<bool>(
      ChannelConstants.methodCheckRecordingPermission,
    );
  }

  /// Requests a native screenshot capture and returns its file path.
  Future<String?> captureScreenshot() async {
    return _invokeUnimplemented<String?>(
      ChannelConstants.methodCaptureScreenshot,
    );
  }

  /// Initiates a native testing session with approved configuration.
  Future<void> startTestSession(Map<String, Object?> config) async {
    await _invokeUnimplemented<void>(
      ChannelConstants.methodStartTestSession,
      arguments: config,
    );
  }

  /// Stops an active native testing session.
  Future<void> stopTestSession(String sessionId) async {
    await _invokeUnimplemented<void>(
      ChannelConstants.methodStopTestSession,
      arguments: <String, Object?>{'sessionId': sessionId},
    );
  }

  Future<Map<Object?, Object?>> _invokeMap(
    String method, {
    Object? arguments,
  }) async {
    final response = await _invoke<Map<Object?, Object?>>(
      method,
      arguments: arguments,
    );
    if (response == null) {
      throw NativeBridgeException(
        code: 'empty_response',
        methodName: method,
        message: 'Native channel returned null for "$method".',
      );
    }
    return response;
  }

  Future<bool> _invokeBool(String method, {Object? arguments}) async {
    final response = await _invoke<bool>(method, arguments: arguments);
    return response ?? false;
  }

  Future<void> _invokeVoid(String method, {Object? arguments}) async {
    await _invoke<Object?>(method, arguments: arguments);
  }

  Future<List<Object?>> _invokeList(String method, {Object? arguments}) async {
    final response = await _invoke<List<Object?>>(method, arguments: arguments);
    return response ?? const <Object?>[];
  }

  Future<T?> _invoke<T>(String method, {Object? arguments}) async {
    try {
      return await _methodChannel.invokeMethod<T>(method, arguments);
    } on MissingPluginException catch (e) {
      throw NativeBridgeException(
        code: 'missing_plugin',
        methodName: method,
        message:
            e.message ??
            'No Android handler registered for "${_methodChannel.name}" / "$method".',
      );
    } on PlatformException catch (e) {
      throw NativeBridgeException(
        code: e.code,
        methodName: method,
        message: e.message ?? 'Native platform error in "$method".',
        details: e.details,
      );
    }
  }

  Future<T> _invokeUnimplemented<T>(
    String method, {
    Object? arguments,
  }) async {
    try {
      await _methodChannel.invokeMethod<Object?>(method, arguments);
    } on MissingPluginException {
      throw NativeBridgeException(
        code: 'not_implemented',
        methodName: method,
        message:
            'Method "$method" is reserved for a later TestPilot phase and is not implemented in Phase 0.',
      );
    } on PlatformException catch (e) {
      throw NativeBridgeException(
        code: e.code,
        methodName: method,
        message: e.message ?? 'Native platform error in "$method".',
        details: e.details,
      );
    }

    throw NativeBridgeException(
      code: 'not_implemented',
      methodName: method,
      message:
          'Method "$method" is reserved for a later TestPilot phase and cannot succeed in Phase 0.',
    );
  }
}
