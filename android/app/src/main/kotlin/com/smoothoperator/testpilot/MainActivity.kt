package com.smoothoperator.testpilot

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Main Flutter entrypoint activity that registers TestPilot's native platform channels.
 */
class MainActivity : FlutterActivity() {

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var bridgeHandler: NativeBridgeHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val handler = NativeBridgeHandler(applicationContext)
        bridgeHandler = handler

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        methodChannel = MethodChannel(messenger, NativeBridgeHandler.METHOD_CHANNEL_NAME).apply {
            setMethodCallHandler(handler)
        }
        eventChannel = EventChannel(messenger, NativeBridgeHandler.EVENT_CHANNEL_NAME).apply {
            setStreamHandler(handler)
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
