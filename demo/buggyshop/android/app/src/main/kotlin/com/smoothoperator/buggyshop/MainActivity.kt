package com.smoothoperator.buggyshop

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.smoothoperator.buggyshop/crash",
        ).setMethodCallHandler { call, result ->
            if (call.method == "validateName") {
                val name = call.argument<String>("name") ?: ""
                if (name.length > 60) {
                    // Planted bug #1: uncaught exception on Android main thread crashes the app.
                    // Posted: thrown inside this handler, Flutter would catch it.
                    Handler(Looper.getMainLooper()).post {
                        throw RuntimeException(
                            "SQLiteConstraintException: Full name length ${name.length} > 60",
                        )
                    }
                }
                result.success(true)
            } else {
                result.notImplemented()
            }
        }
    }
}
