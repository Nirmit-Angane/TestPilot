package com.smoothoperator.testpilot

import java.io.BufferedReader
import java.io.InputStreamReader
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Streams `FATAL EXCEPTION` and `E/flutter` lines from logcat when
 * `READ_LOGS` is granted (typically via adb). Fails silently if unavailable.
 */
class LogcatReader(
    private val onErrorLine: (type: String, line: String) -> Unit,
) {
    private val running = AtomicBoolean(false)
    private var workerThread: Thread? = null
    private var process: Process? = null

    fun start(targetPackage: String) {
        if (running.getAndSet(true)) return
        workerThread = Thread {
            try {
                Runtime.getRuntime().exec(arrayOf("logcat", "-c")).waitFor()
                val proc = Runtime.getRuntime().exec(
                    arrayOf("logcat", "-v", "brief", "*:E")
                )
                process = proc
                val reader = BufferedReader(InputStreamReader(proc.inputStream))
                while (running.get()) {
                    val line = reader.readLine() ?: break
                    if (line.contains("FATAL EXCEPTION") ||
                        (line.contains(targetPackage) && line.contains("Exception"))
                    ) {
                        onErrorLine("crash_detected", line.take(280))
                    } else if (line.contains("E/flutter") || line.contains("flutter :")) {
                        onErrorLine("flutter_error", line.take(280))
                    }
                }
            } catch (_: Throwable) {
                // READ_LOGS not granted or logcat unavailable; ignore gracefully.
            } finally {
                stop()
            }
        }.apply {
            isDaemon = true
            name = "TestPilot-LogcatReader"
            start()
        }
    }

    fun stop() {
        running.set(false)
        try {
            process?.destroy()
        } catch (_: Throwable) {}
        process = null
        workerThread = null
    }
}
