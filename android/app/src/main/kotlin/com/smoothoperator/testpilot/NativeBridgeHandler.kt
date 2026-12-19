package com.smoothoperator.testpilot

import android.content.Context
import android.os.Build
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Handles Phase 0 Flutter-to-Android platform channel communication.
 *
 * Only safe diagnostic metadata (`deviceInfo`) and channel lifecycle wiring are
 * implemented in Phase 0. Accessibility, app control, and screen recording calls
 * explicitly respond with `notImplemented()` until their respective phases.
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

            // Phase 1+ capabilities intentionally left unimplemented in Phase 0.
            METHOD_IS_SERVICE_ENABLED,
            METHOD_OPEN_ACCESSIBILITY_SETTINGS,
            METHOD_LIST_INSTALLED_APPS,
            METHOD_LAUNCH_APP,
            METHOD_SET_TARGET,
            METHOD_GET_SCREEN,
            METHOD_PERFORM_ACTION,
            METHOD_TAP_AT,
            METHOD_GLOBAL_ACTION,
            METHOD_WAIT_FOR_IDLE,
            METHOD_START_RECORDING,
            METHOD_STOP_RECORDING -> result.notImplemented()

            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    fun dispose() {
        eventSink = null
    }
}
