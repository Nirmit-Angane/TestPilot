package com.smoothoperator.testpilot

import android.content.Intent
import android.content.Context
import android.os.Build
import android.os.StatFs
import android.provider.Settings
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Handles Flutter-to-Android platform channel communication (`testpilot/native`
 * and `testpilot/events`).
 */
class NativeBridgeHandler(
    private val applicationContext: Context,
    private val activity: MainActivity? = null,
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
        const val METHOD_TRIM_CLIP = "trimClip"
        const val METHOD_START_MODEL_DOWNLOAD = "startModelDownload"
        const val METHOD_PAUSE_MODEL_DOWNLOAD = "pauseModelDownload"
        const val METHOD_CANCEL_MODEL_DOWNLOAD = "cancelModelDownload"
        const val METHOD_GET_MODEL_DOWNLOAD_STATUS = "getModelDownloadStatus"
        const val METHOD_LOAD_LOCAL_MODEL = "loadLocalModel"
        const val METHOD_UNLOAD_LOCAL_MODEL = "unloadLocalModel"
        const val METHOD_GET_LOCAL_MODEL_STATUS = "getLocalModelStatus"
        const val METHOD_GENERATE_LOCAL_AI_TEXT = "generateLocalAiText"
    }

    private var eventSink: EventChannel.EventSink? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_DEVICE_INFO -> {
                val appInfo = applicationContext.applicationInfo
                val externalFilesDir = applicationContext.getExternalFilesDir(null)
                val storageRoot = (externalFilesDir ?: applicationContext.filesDir).absolutePath
                val freeStorageBytes = try {
                    StatFs(storageRoot).availableBytes
                } catch (_: Throwable) {
                    0L
                }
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
                    "freeStorageBytes" to freeStorageBytes,
                    "externalFilesDir" to (externalFilesDir?.absolutePath ?: ""),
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
                    ApkInspector.launchApp(applicationContext, packageName, call.argument<Boolean>("fresh") == true)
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

            METHOD_CAPTURE_SCREENSHOT -> {
                val service = TestPilotAccessibilityService.instance
                if (service == null) {
                    result.error(
                        "service_not_connected",
                        "TestPilot AccessibilityService is not enabled or connected.",
                        null,
                    )
                    return
                }
                service.captureScreenshot { path, errorCode ->
                    if (path != null) {
                        result.success(path)
                    } else {
                        result.error(errorCode ?: "screenshot_failed", "Screenshot capture failed ($errorCode)", null)
                    }
                }
            }

            METHOD_CHECK_RECORDING_PERMISSION -> {
                result.success(RecorderService.hasConsent() || RecorderService.isRecording)
            }

            METHOD_START_RECORDING -> {
                val customPath = call.argument<String>("outputPath")
                val outPath = if (!customPath.isNullOrBlank()) {
                    customPath
                } else {
                    val dir = File(applicationContext.filesDir, "evidence/videos").apply { mkdirs() }
                    File(dir, "session_${System.currentTimeMillis()}.mp4").absolutePath
                }
                if (RecorderService.hasConsent()) {
                    RecorderService.start(applicationContext, outPath)
                    result.success(null)
                } else if (activity != null) {
                    activity.requestRecordingConsentAndStart(outPath, result)
                } else {
                    result.error("no_activity", "Activity unavailable for MediaProjection consent", null)
                }
            }

            METHOD_STOP_RECORDING -> {
                result.success(RecorderService.stop(applicationContext))
            }

            METHOD_TRIM_CLIP -> {
                val videoPath = call.argument<String>("videoPath")
                val outputPath = call.argument<String>("outputPath")
                val startMs = call.argument<Number>("startMs")?.toLong() ?: 0L
                val endMs = call.argument<Number>("endMs")?.toLong() ?: 0L
                if (videoPath.isNullOrBlank() || outputPath.isNullOrBlank()) {
                    result.error("invalid_args", "videoPath and outputPath are required", null)
                    return
                }
                Thread {
                    val trimmed = ClipTrimmer.trimClip(videoPath, startMs, endMs, outputPath)
                    android.os.Handler(android.os.Looper.getMainLooper()).post {
                        result.success(trimmed)
                    }
                }.start()
            }

            METHOD_START_MODEL_DOWNLOAD -> {
                val url = call.argument<String>("url")
                val destPath = call.argument<String>("destPath")
                val expectedBytes = call.argument<Number>("expectedBytes")?.toLong() ?: 0L
                val sha256 = call.argument<String>("sha256") ?: ""
                val modelName = call.argument<String>("modelName") ?: "Gemma 4 E2B"
                if (url.isNullOrBlank() || destPath.isNullOrBlank()) {
                    result.error("invalid_args", "url and destPath are required", null)
                    return
                }
                try {
                    ModelDownloadService.startOrResume(
                        context = applicationContext,
                        url = url,
                        destPath = destPath,
                        expectedBytes = expectedBytes,
                        sha256 = sha256,
                        modelName = modelName,
                    )
                    result.success(null)
                } catch (e: Throwable) {
                    result.error(
                        "model_download_start_failed",
                        e.message ?: "Failed to start foreground model download",
                        null,
                    )
                }
            }

            METHOD_PAUSE_MODEL_DOWNLOAD -> {
                ModelDownloadService.pause(applicationContext)
                result.success(null)
            }

            METHOD_CANCEL_MODEL_DOWNLOAD -> {
                val destPath = call.argument<String>("destPath")
                ModelDownloadService.cancel(applicationContext, destPath)
                result.success(null)
            }

            METHOD_GET_MODEL_DOWNLOAD_STATUS -> {
                result.success(ModelDownloadService.getStatusMap())
            }

            METHOD_LOAD_LOCAL_MODEL -> {
                val modelPath = call.argument<String>("modelPath")
                if (modelPath.isNullOrBlank()) {
                    result.error("invalid_args", "modelPath is required", null)
                    return
                }
                LocalLlmManager.loadModelAsync(applicationContext, modelPath) { outcome ->
                    outcome.onSuccess { status -> result.success(status) }
                    outcome.onFailure { err ->
                        result.error(
                            "local_model_load_failed",
                            err.message ?: "Failed to load on-device model",
                            null,
                        )
                    }
                }
            }

            METHOD_UNLOAD_LOCAL_MODEL -> {
                LocalLlmManager.unloadModelAsync {
                    result.success(null)
                }
            }

            METHOD_GET_LOCAL_MODEL_STATUS -> {
                result.success(LocalLlmManager.getStatusMap())
            }

            METHOD_GENERATE_LOCAL_AI_TEXT -> {
                val modelPath = call.argument<String>("modelPath")
                val systemPrompt = call.argument<String>("systemPrompt") ?: ""
                val userPrompt = call.argument<String>("userPrompt")
                val imagePath = call.argument<String>("imagePath")
                val temperature = call.argument<Number>("temperature")?.toDouble() ?: 0.2
                if (userPrompt.isNullOrBlank()) {
                    result.error("invalid_args", "userPrompt is required", null)
                    return
                }
                LocalLlmManager.generateTextAsync(
                    context = applicationContext,
                    modelPath = modelPath,
                    systemPrompt = systemPrompt,
                    userPrompt = userPrompt,
                    imagePath = imagePath,
                    temperature = temperature,
                ) { outcome ->
                    outcome.onSuccess { payload -> result.success(payload) }
                    outcome.onFailure { err ->
                        result.error(
                            "local_model_inference_failed",
                            err.message ?: "On-device inference failed",
                            null,
                        )
                    }
                }
            }

            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        TestPilotAccessibilityService.setEventListener { payload ->
            eventSink?.success(payload)
        }
        ModelDownloadService.setEventListener { payload ->
            eventSink?.success(payload)
        }
    }

    override fun onCancel(arguments: Any?) {
        TestPilotAccessibilityService.setEventListener(null)
        ModelDownloadService.setEventListener(null)
        eventSink = null
    }

    fun dispose() {
        TestPilotAccessibilityService.setEventListener(null)
        ModelDownloadService.setEventListener(null)
        eventSink = null
    }
}
