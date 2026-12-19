package com.smoothoperator.testpilot

import android.content.Intent
import android.content.Context
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Handles Flutter-to-Android platform channel communication (`testpilot/native`
 * and `testpilot/events`).
 *
 * Phase A2 implements APK inspection/installation, app launching, and the
 * AccessibilityService vertical slice (`isServiceEnabled`, `setTarget`,
 * `getScreen`, `performAction`, `tapAt`, `globalAction`, `waitForIdle`).
 * Recording and session foreground service methods remain `notImplemented()`
 * until Phase B/C.
 */
class NativeBridgeHandler(
    private val applicationContext: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL_NAME = "testpilot/native"
        const val EVENT_CHANNEL_NAME = "testpilot/events"

        const val METHOD_DEVICE_INFO = "deviceInfo"
        const val METHOD_IS_SERVICE_ENABLED = "isServiceEnabled"
        const val METHOD_OPEN_ACCESSIBILITY_SETTINGS = "openAccessibilitySettings"
        const val METHOD_LIST_INSTALLED_APPS = "listInstalledApps"
        const val METHOD_LAUNCH_APP = "launchApp"
        const val METHOD_SET_TARGET = "setTarget"
        const val METHOD_GET_SCREEN = "getScreen"
        const val METHOD_PERFORM_ACTION = "performAction"
        const val METHOD_TAP_AT = "tapAt"
        const val METHOD_GLOBAL_ACTION = "globalAction"
        const val METHOD_WAIT_FOR_IDLE = "waitForIdle"
        const val METHOD_START_RECORDING = "startRecording"
        const val METHOD_STOP_RECORDING = "stopRecording"

        const val METHOD_INSPECT_APK = "inspectApk"
        const val METHOD_IS_APP_INSTALLED = "isAppInstalled"
        const val METHOD_INSTALL_APK = "installApk"
        const val METHOD_CHECK_RECORDING_PERMISSION = "checkRecordingPermission"
        const val METHOD_CAPTURE_SCREENSHOT = "captureScreenshot"
        const val METHOD_START_TEST_SESSION = "startTestSession"
        const val METHOD_STOP_TEST_SESSION = "stopTestSession"
    }

    private var eventSink: EventChannel.EventSink? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_DEVICE_INFO -> {
                val appInfo = applicationContext.applicationInfo
                val payload = hashMapOf<String, Any>(
                    "bridgeConnected" to true,
                    "platform" to "android",
                    "manufacturer" to Build.MANUFACTURER,
                    "model" to Build.MODEL,
                    "brand" to Build.BRAND,
                    "device" to Build.DEVICE,
                    "sdkInt" to Build.VERSION.SDK_INT,
                    "release" to Build.VERSION.RELEASE,
                    "packageName" to applicationContext.packageName,
                    "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                    "minSdk" to appInfo.minSdkVersion,
                    "targetSdk" to appInfo.targetSdkVersion,
                    "methodChannel" to METHOD_CHANNEL_NAME,
                    "eventChannel" to EVENT_CHANNEL_NAME,
                )
                result.success(payload)
            }

            METHOD_INSPECT_APK -> {
                val filePath = call.argument<String>("filePath")
                if (filePath.isNullOrBlank()) {
                    result.error("invalid_args", "filePath is required", null)
                    return
                }
                try {
                    result.success(ApkInspector.inspectApk(applicationContext, filePath))
                } catch (e: Throwable) {
                    result.error("apk_inspect_failed", e.message ?: "Failed to inspect APK", null)
                }
            }

            METHOD_IS_APP_INSTALLED -> {
                val packageName = call.argument<String>("packageName") ?: ""
                result.success(ApkInspector.isAppInstalled(applicationContext, packageName))
            }

            METHOD_INSTALL_APK -> {
                val filePath = call.argument<String>("filePath")
                if (filePath.isNullOrBlank()) {
                    result.error("invalid_args", "filePath is required", null)
                    return
                }
                try {
                    ApkInspector.installApk(applicationContext, filePath)
                    result.success(null)
                } catch (e: Throwable) {
                    result.error("apk_install_failed", e.message ?: "Failed to start APK installer", null)
                }
            }

            METHOD_LIST_INSTALLED_APPS -> {
                try {
                    result.success(ApkInspector.listInstalledApps(applicationContext))
                } catch (e: Throwable) {
                    result.error("list_apps_failed", e.message ?: "Failed to list installed apps", null)
                }
            }

            METHOD_LAUNCH_APP -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("invalid_args", "packageName is required", null)
                    return
                }
                try {
                    ApkInspector.launchApp(applicationContext, packageName)
                    result.success(null)
                } catch (e: Throwable) {
                    result.error("launch_failed", e.message ?: "Failed to launch $packageName", null)
                }
            }

            METHOD_IS_SERVICE_ENABLED -> {
                result.success(TestPilotAccessibilityService.isEnabled(applicationContext))
            }

            METHOD_OPEN_ACCESSIBILITY_SETTINGS -> {
                val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                applicationContext.startActivity(intent)
                result.success(null)
            }

            METHOD_SET_TARGET -> {
                val packageName = call.argument<String>("packageName")
                TestPilotAccessibilityService.setTarget(packageName)
                result.success(null)
            }

            METHOD_GET_SCREEN -> {
                val service = TestPilotAccessibilityService.instance
                if (service == null) {
                    result.error(
                        "service_not_connected",
                        "TestPilot AccessibilityService is not enabled or connected.",
                        null,
                    )
                    return
                }
                result.success(service.getScreenSnapshot())
            }

            METHOD_PERFORM_ACTION -> {
                val service = TestPilotAccessibilityService.instance
                if (service == null) {
                    result.error(
                        "service_not_connected",
                        "TestPilot AccessibilityService is not enabled or connected.",
                        null,
                    )
                    return
                }
                @Suppress("UNCHECKED_CAST")
                val payload = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                result.success(service.performAction(payload))
            }

            METHOD_TAP_AT -> {
                val service = TestPilotAccessibilityService.instance
                if (service == null) {
                    result.error(
                        "service_not_connected",
                        "TestPilot AccessibilityService is not enabled or connected.",
                        null,
                    )
                    return
                }
                val x = (call.argument<Number>("x"))?.toFloat()
                val y = (call.argument<Number>("y"))?.toFloat()
                if (x == null || y == null) {
                    result.error("invalid_args", "x and y coordinates are required", null)
                    return
                }
                result.success(service.tapAt(x, y))
            }

            METHOD_GLOBAL_ACTION -> {
                val service = TestPilotAccessibilityService.instance
                if (service == null) {
                    result.error(
                        "service_not_connected",
                        "TestPilot AccessibilityService is not enabled or connected.",
                        null,
                    )
                    return
                }
                val code = call.argument<Number>("actionCode")?.toInt()
                if (code == null) {
                    result.error("invalid_args", "actionCode is required", null)
                    return
                }
                result.success(service.performGlobalAction(code))
            }

            METHOD_WAIT_FOR_IDLE -> {
                val service = TestPilotAccessibilityService.instance
                if (service == null) {
                    result.error(
                        "service_not_connected",
                        "TestPilot AccessibilityService is not enabled or connected.",
                        null,
                    )
                    return
                }
                val timeoutMs = call.argument<Number>("timeoutMs")?.toInt() ?: 3000
                result.success(service.waitForIdle(timeoutMs))
            }

            METHOD_START_TEST_SESSION -> {
                val packageName = call.argument<String>("packageName")
                if (packageName.isNullOrBlank()) {
                    result.error("invalid_args", "packageName is required", null)
                    return
                }
                if (!TestPilotAccessibilityService.isEnabled(applicationContext)) {
                    result.error(
                        "accessibility_disabled",
                        "Enable TestPilot Accessibility Service in Android Settings before starting a test.",
                        null,
                    )
                    return
                }
                try {
                    val appName = call.argument<String>("appName") ?: packageName
                    SessionForegroundService.start(applicationContext, appName)
                    TestPilotAccessibilityService.setTarget(packageName)
                    ApkInspector.launchApp(applicationContext, packageName)
                    result.success(null)
                } catch (e: Throwable) {
                    SessionForegroundService.stop(applicationContext)
                    TestPilotAccessibilityService.setTarget(null)
                    result.error("session_start_failed", e.message ?: "Failed to start test session", null)
                }
            }

            METHOD_STOP_TEST_SESSION -> {
                TestPilotAccessibilityService.setTarget(null)
                SessionForegroundService.stop(applicationContext)
                result.success(null)
            }

            // Phase C capabilities intentionally left unimplemented until recording phase.
            METHOD_START_RECORDING,
            METHOD_STOP_RECORDING,
            METHOD_CHECK_RECORDING_PERMISSION,
            METHOD_CAPTURE_SCREENSHOT -> result.notImplemented()

            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        TestPilotAccessibilityService.setEventListener { payload ->
            eventSink?.success(payload)
        }
    }

    override fun onCancel(arguments: Any?) {
        TestPilotAccessibilityService.setEventListener(null)
        eventSink = null
    }

    fun dispose() {
        TestPilotAccessibilityService.setEventListener(null)
        eventSink = null
    }
}
