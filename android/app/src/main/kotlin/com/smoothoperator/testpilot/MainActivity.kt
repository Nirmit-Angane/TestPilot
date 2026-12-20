package com.smoothoperator.testpilot

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Main Flutter entrypoint activity that registers TestPilot's native platform channels
 * and handles MediaProjection screen-recording consent results.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val REQUEST_MEDIA_PROJECTION = 4201
    }

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var bridgeHandler: NativeBridgeHandler? = null
    private var pendingRecordingOutputPath: String? = null
    private var pendingRecordingResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Lock edge-to-edge before the first Flutter frame so SurfaceView never
        // resizes between full-screen and nav-bar-inset bounds on Android 11+.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
            window.isStatusBarContrastEnforced = false
        }
        val controller = WindowCompat.getInsetsController(window, window.decorView)
        controller.isAppearanceLightStatusBars = false
        controller.isAppearanceLightNavigationBars = false
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val handler = NativeBridgeHandler(applicationContext, this)
        bridgeHandler = handler

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        methodChannel = MethodChannel(messenger, NativeBridgeHandler.METHOD_CHANNEL_NAME).apply {
            setMethodCallHandler(handler)
        }
        eventChannel = EventChannel(messenger, NativeBridgeHandler.EVENT_CHANNEL_NAME).apply {
            setStreamHandler(handler)
        }
    }

    fun requestRecordingConsentAndStart(outputPath: String, result: MethodChannel.Result) {
        pendingRecordingOutputPath = outputPath
        pendingRecordingResult = result
        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        @Suppress("DEPRECATION")
        startActivityForResult(mpm.createScreenCaptureIntent(), REQUEST_MEDIA_PROJECTION)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_MEDIA_PROJECTION) {
            val result = pendingRecordingResult
            val outputPath = pendingRecordingOutputPath
            pendingRecordingResult = null
            pendingRecordingOutputPath = null

            RecorderService.setConsent(resultCode, data)
            if (RecorderService.hasConsent() && !outputPath.isNullOrBlank()) {
                RecorderService.start(applicationContext, outputPath)
                result?.success(null)
            } else {
                result?.error("recording_denied", "Screen recording permission was denied.", null)
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        bridgeHandler?.dispose()
        methodChannel = null
        eventChannel = null
        bridgeHandler = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
