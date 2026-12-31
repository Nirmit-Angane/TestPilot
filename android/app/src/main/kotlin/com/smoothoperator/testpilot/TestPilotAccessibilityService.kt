package com.smoothoperator.testpilot

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.accessibilityservice.GestureDescription
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Path
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.view.Display
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * TestPilot's Android AccessibilityService for reading active UI hierarchies
 * and executing approved user interactions during a test session.
 *
 * Remains idle when [targetPackage] is null.
 */
class TestPilotAccessibilityService : AccessibilityService() {

    companion object {
        @Volatile
        var instance: TestPilotAccessibilityService? = null
            private set

        @Volatile
        var targetPackage: String? = null
            private set

        @Volatile
        private var eventListener: ((Map<String, Any?>) -> Unit)? = null

        fun setEventListener(listener: ((Map<String, Any?>) -> Unit)?) {
            eventListener = listener
        }

        fun setTarget(packageName: String?) {
            val cleaned = packageName?.takeIf { it.isNotBlank() }
            targetPackage = cleaned
            val svc = instance ?: return
            if (cleaned != null) {
                svc.startSessionHelpers(cleaned)
            } else {
                svc.stopSessionHelpers()
            }
        }

        fun isEnabled(context: Context): Boolean {
            if (instance != null) return true
            val am = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
            val enabledServices = am?.getEnabledAccessibilityServiceList(
                AccessibilityServiceInfo.FEEDBACK_ALL_MASK
            )
            val expectedComponent = ComponentName(
                context.packageName,
                TestPilotAccessibilityService::class.java.name,
            )
            if (enabledServices != null) {
                for (service in enabledServices) {
                    val info = service.resolveInfo?.serviceInfo ?: continue
                    if (info.packageName == expectedComponent.packageName &&
                        info.name == expectedComponent.className
                    ) {
                        return true
                    }
                }
            }
            val settingValue = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
            ) ?: return false
            val splitter = TextUtils.SimpleStringSplitter(':')
            splitter.setString(settingValue)
            while (splitter.hasNext()) {
                val component = ComponentName.unflattenFromString(splitter.next())
                if (component == expectedComponent) return true
            }
            return false
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val lastNodeCache = HashMap<String, AccessibilityNodeInfo>()
    private var overlayController: OverlayController? = null
    private var logcatReader: LogcatReader? = null
    @Volatile
    private var lastEventTimestampMs: Long = 0L
    @Volatile
    private var lastScreenshotTimestampMs: Long = 0L
    @Volatile
    private var lastForegroundPackage: String? = null
    @Volatile
    private var lastActivityName: String? = null

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        overlayController = OverlayController(this) {
            setTarget(null)
            SessionForegroundService.stop(applicationContext)
            emitEvent(
                type = "session_stop_requested",
                pkg = packageName,
                screenName = "Overlay",
                message = "Tester tapped Stop on floating overlay",
            )
        }
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        stopSessionHelpers()
        overlayController = null
        instance = null
        lastNodeCache.clear()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        stopSessionHelpers()
        overlayController = null
        instance = null
        lastNodeCache.clear()
        super.onDestroy()
    }

    private fun startSessionHelpers(targetPkg: String) {
        mainHandler.post {
            overlayController?.show(targetPkg.substringAfterLast('.'))
        }
        if (logcatReader == null) {
            logcatReader = LogcatReader { eventType, line ->
                emitEvent(
                    type = eventType,
                    pkg = targetPkg,
                    screenName = lastActivityName ?: targetPkg,
                    message = line,
                )
            }.also { it.start(targetPkg) }
        }
    }

    private fun stopSessionHelpers() {
        mainHandler.post {
            overlayController?.hide()
        }
        logcatReader?.stop()
        logcatReader = null
    }

    override fun onInterrupt() {
        // No audio feedback to interrupt.
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return

        val activeTarget = targetPackage ?: return
        lastEventTimestampMs = SystemClock.elapsedRealtime()

        val eventType = event.eventType
        if (eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            val className = event.className?.toString()
            if (!className.isNullOrBlank()) {
                lastActivityName = className
            }
            if (pkg != lastForegroundPackage) {
                lastForegroundPackage = pkg
                emitEvent(
                    type = "foreground_changed",
                    pkg = pkg,
                    screenName = className ?: pkg,
                    message = "Foreground package changed to $pkg",
                    payload = hashMapOf("activityName" to className),
                )
            }
            if (pkg == activeTarget || pkg == "com.android.packageinstaller" ||
                pkg == "com.google.android.permissioncontroller" || pkg == "android"
            ) {
                emitEvent(
                    type = "screen_changed",
                    pkg = pkg,
                    screenName = className ?: pkg,
                    message = "Window state changed",
                    payload = hashMapOf(
                        "activityName" to className,
                        "windowId" to event.windowId,
                    ),
                )
            }
        }
    }

    fun getScreenSnapshot(): Map<String, Any?> {
        val (screenWidth, screenHeight) = getScreenDimensions()
        val roots = ArrayList<AccessibilityNodeInfo>()
        var imeVisible = false
        var imeTop: Int? = null
        // Never assume the target: after a crash it would look like a blank app.
        var currentPkg = ""
        var ownAppOnTop = false

        val currentWindows = windows
        if (currentWindows != null && currentWindows.isNotEmpty()) {
            for (window in currentWindows) {
                if (window.type == AccessibilityWindowInfo.TYPE_ACCESSIBILITY_OVERLAY) {
                    continue
                }
                if (window.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD) {
                    imeVisible = true
                    val imeRect = Rect()
                    window.getBoundsInScreen(imeRect)
                    imeTop = imeRect.top
                    continue
                }
                val root = window.root ?: continue
                val rootPkg = root.packageName?.toString() ?: ""
                if (rootPkg == packageName &&
                    window.type == AccessibilityWindowInfo.TYPE_APPLICATION
                ) {
                    ownAppOnTop = true
                }
                if (rootPkg == packageName || rootPkg == "com.android.systemui") continue

                val isAllowedDialogPkg = rootPkg == "android" ||
                    rootPkg == "com.google.android.permissioncontroller" ||
                    rootPkg == "com.android.packageinstaller"
                val target = targetPackage
                val isTargetAppWindow =
                    window.type == AccessibilityWindowInfo.TYPE_APPLICATION &&
                        (target == null || rootPkg == target || isAllowedDialogPkg)
                val isSystemDialogWindow =
                    window.type == AccessibilityWindowInfo.TYPE_SYSTEM && isAllowedDialogPkg

                if (isTargetAppWindow || isSystemDialogWindow) {
                    if (currentPkg.isBlank() || rootPkg == target) {
                        currentPkg = rootPkg
                    }
                    roots.add(root)
                }
            }
        }

        if (roots.isEmpty()) {
            rootInActiveWindow?.let { root ->
                val rootPkg = root.packageName?.toString() ?: ""
                // The shade or volume panel on top is not the app going away.
                if (rootPkg != packageName && rootPkg != "com.android.systemui") {
                    currentPkg = rootPkg
                    roots.add(root)
                }
            }
        }

        // A crashed app drops back to TestPilot. Say so, but never read our own nodes.
        if (roots.isEmpty() && ownAppOnTop) currentPkg = packageName

        val serialized = NodeSerializer.serialize(roots, screenWidth, screenHeight)
        lastNodeCache.clear()
        lastNodeCache.putAll(serialized.nodeCache)

        return hashMapOf(
            "schemaVersion" to 1,
            "timestampMs" to System.currentTimeMillis(),
            "packageName" to currentPkg,
            "activityName" to (lastActivityName ?: ""),
            "screenWidth" to screenWidth,
            "screenHeight" to screenHeight,
            "imeVisible" to imeVisible,
            "imeTop" to imeTop,
            "secure" to false,
            "nodes" to serialized.nodes,
        )
    }

    fun performAction(payload: Map<String, Any?>): Map<String, Any?> {
        val startMs = SystemClock.elapsedRealtime()
        val actionType = (payload["actionType"] as? String)?.lowercase(Locale.ROOT) ?: "tap"
        var usedFallback = false

        if (actionType == "global") {
            val code = (payload["globalActionCode"] as? Number)?.toInt() ?: GLOBAL_ACTION_BACK
            val ok = performGlobalAction(code)
            return actionResult(ok, if (ok) null else "performGlobalAction($code) failed", startMs, false)
        }

        val nodeId = payload["nodeId"] as? String
        val node = resolveNode(nodeId, payload)

        val ok: Boolean
        var error: String? = null

        when (actionType) {
            "tap" -> {
                if (node != null && node.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
                    ok = true
                } else {
                    val center = centerFromBounds(payload["bounds"], node)
                    if (center != null) {
                        usedFallback = true
                        ok = tapAt(center.first, center.second)
                        if (!ok) error = "Gesture tap fallback failed at (${center.first}, ${center.second})"
                    } else {
                        ok = false
                        error = "Target node not found and no bounds available"
                    }
                }
            }

            "long_press" -> {
                ok = node?.performAction(AccessibilityNodeInfo.ACTION_LONG_CLICK) ?: false
                if (!ok) error = "ACTION_LONG_CLICK failed or node unavailable"
            }

            "type" -> {
                val text = payload["text"]?.toString() ?: ""
                var targetNode = node
                val tapCenter = run {
                    val x = (payload["x"] as? Number)?.toFloat()
                    val y = (payload["y"] as? Number)?.toFloat()
                    if (x != null && y != null) Pair(x, y)
                    else centerFromBounds(payload["bounds"], node)
                }
                if (targetNode == null && tapCenter != null) {
                    tapAt(tapCenter.first, tapCenter.second)
                    SystemClock.sleep(300L)
                    targetNode = rootInActiveWindow?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
                        ?: findEditableAt(tapCenter.first, tapCenter.second)
                }
                if (targetNode == null) {
                    ok = false
                    error = "Target editable node not found"
                } else {
                    targetNode.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                    targetNode.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
                    SystemClock.sleep(100L)
                    val args = Bundle().apply {
                        putCharSequence(
                            AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
                            text,
                        )
                    }
                    var typed = targetNode.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
                    if (!typed) {
                        // Clipboard + ACTION_PASTE fallback for custom/Flutter inputs.
                        val cm = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                        cm?.setPrimaryClip(ClipData.newPlainText("testpilot_input", text))
                        typed = targetNode.performAction(AccessibilityNodeInfo.ACTION_PASTE)
                    }
                    ok = typed
                    if (!ok) error = "ACTION_SET_TEXT and ACTION_PASTE failed"
                }
            }

            "clear" -> {
                if (node == null) {
                    ok = false
                    error = "Target editable node not found"
                } else {
                    val args = Bundle().apply {
                        putCharSequence(
                            AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
                            "",
                        )
                    }
                    ok = node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
                    if (!ok) error = "Clear ACTION_SET_TEXT failed"
                }
            }

            "scroll" -> {
                val direction = (payload["direction"] as? String)?.lowercase(Locale.ROOT) ?: "forward"
                val scrollAction = if (direction == "backward" || direction == "up") {
                    AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
                } else {
                    AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
                }
                ok = node?.performAction(scrollAction) ?: false
                if (!ok) error = "Scroll action failed or node unavailable"
            }

            else -> {
                ok = false
                error = "Unsupported actionType: $actionType"
            }
        }

        return actionResult(ok, error, startMs, usedFallback)
    }

    fun tapAt(x: Float, y: Float): Boolean =
        overlayController?.letThrough(x, y) { dispatchTap(x, y) } ?: dispatchTap(x, y)

    private fun dispatchTap(x: Float, y: Float): Boolean {
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0L, 60L)
        val gesture = GestureDescription.Builder().addStroke(stroke).build()
        val latch = CountDownLatch(1)
        val success = AtomicBoolean(false)

        val dispatched = dispatchGesture(
            gesture,
            object : GestureResultCallback() {
                override fun onCompleted(gestureDescription: GestureDescription?) {
                    success.set(true)
                    latch.countDown()
                }

                override fun onCancelled(gestureDescription: GestureDescription?) {
                    success.set(false)
                    latch.countDown()
                }
            },
            mainHandler,
        )
        if (!dispatched) return false
        latch.await(1500, TimeUnit.MILLISECONDS)
        return success.get()
    }

    fun waitForIdle(timeoutMs: Int): Boolean {
        val clamped = timeoutMs.coerceIn(100, 5000).toLong()
        val start = SystemClock.elapsedRealtime()
        while (SystemClock.elapsedRealtime() - start < clamped) {
            val sinceLastEvent = SystemClock.elapsedRealtime() - lastEventTimestampMs
            if (sinceLastEvent >= 350L) {
                return true
            }
            SystemClock.sleep(100L)
        }
        return false
    }

    fun captureScreenshot(callback: (path: String?, errorCode: String?) -> Unit) {
        val elapsed = SystemClock.elapsedRealtime() - lastScreenshotTimestampMs
        if (elapsed < 1100L) {
            mainHandler.postDelayed({ captureScreenshotInternal(callback) }, 1100L - elapsed)
        } else {
            captureScreenshotInternal(callback)
        }
    }

    private fun captureScreenshotInternal(callback: (path: String?, errorCode: String?) -> Unit) {
        lastScreenshotTimestampMs = SystemClock.elapsedRealtime()
        takeScreenshot(
            Display.DEFAULT_DISPLAY,
            mainExecutor,
            object : TakeScreenshotCallback {
                override fun onSuccess(screenshot: ScreenshotResult) {
                    val buffer = screenshot.hardwareBuffer
                    var hwBitmap: Bitmap? = null
                    var softBitmap: Bitmap? = null
                    var scaledBitmap: Bitmap? = null
                    try {
                        hwBitmap = Bitmap.wrapHardwareBuffer(buffer, screenshot.colorSpace)
                        if (hwBitmap == null) {
                            callback(null, "bitmap_decode_failed")
                            return
                        }
                        softBitmap = hwBitmap.copy(Bitmap.Config.ARGB_8888, false)
                        val maxWidth = 720
                        val outBitmap = if (softBitmap.width > maxWidth) {
                            val targetHeight =
                                (softBitmap.height.toFloat() * maxWidth / softBitmap.width.toFloat()).toInt()
                            scaledBitmap = Bitmap.createScaledBitmap(softBitmap, maxWidth, targetHeight, true)
                            scaledBitmap
                        } else {
                            softBitmap
                        }

                        val dir = File(filesDir, "evidence/screenshots").apply { mkdirs() }
                        val outFile = File(dir, "shot_${System.currentTimeMillis()}.jpg")
                        FileOutputStream(outFile).use { fos ->
                            outBitmap.compress(Bitmap.CompressFormat.JPEG, 72, fos)
                        }
                        callback(outFile.absolutePath, null)
                    } catch (t: Throwable) {
                        callback(null, t.message ?: "screenshot_write_failed")
                    } finally {
                        scaledBitmap?.recycle()
                        softBitmap?.recycle()
                        hwBitmap?.recycle()
                        buffer.close()
                    }
                }

                override fun onFailure(errorCode: Int) {
                    val code = when (errorCode) {
                        ERROR_TAKE_SCREENSHOT_SECURE_WINDOW -> "secure_window"
                        4 -> "interval_too_short"
                        else -> "screenshot_failed_$errorCode"
                    }
                    callback(null, code)
                }
            },
        )
    }

    private fun findEditableAt(x: Float, y: Float): AccessibilityNodeInfo? {
        val currentWindows = windows ?: return null
        fun search(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
            if (node == null) return null
            if (node.isEditable && node.isVisibleToUser) {
                val r = Rect()
                node.getBoundsInScreen(r)
                if (r.contains(x.toInt(), y.toInt())) return node
            }
            for (i in 0 until node.childCount) {
                val found = search(node.getChild(i))
                if (found != null) return found
            }
            return null
        }
        for (w in currentWindows) {
            if (w.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val found = search(w.root)
            if (found != null) return found
        }
        return null
    }

    private fun resolveNode(nodeId: String?, payload: Map<String, Any?>): AccessibilityNodeInfo? {
        if (nodeId != null) {
            val cached = lastNodeCache[nodeId]
            if (cached != null && cached.refresh()) {
                return cached
            }
        }
        val resId = payload["resId"] as? String
        val root = rootInActiveWindow ?: return null
        if (!resId.isNullOrBlank()) {
            val matches = root.findAccessibilityNodeInfosByViewId(resId)
            if (!matches.isNullOrEmpty()) return matches.first()
        }
        val label = payload["fallbackLabel"] as? String
        if (!label.isNullOrBlank()) {
            val matches = root.findAccessibilityNodeInfosByText(label)
            if (!matches.isNullOrEmpty()) return matches.first()
        }
        return null
    }

    @Suppress("UNCHECKED_CAST")
    private fun centerFromBounds(
        rawBounds: Any?,
        node: AccessibilityNodeInfo?,
    ): Pair<Float, Float>? {
        if (rawBounds is Map<*, *>) {
            val left = (rawBounds["left"] as? Number)?.toFloat()
            val top = (rawBounds["top"] as? Number)?.toFloat()
            val right = (rawBounds["right"] as? Number)?.toFloat()
            val bottom = (rawBounds["bottom"] as? Number)?.toFloat()
            if (left != null && top != null && right != null && bottom != null) {
                return Pair((left + right) / 2f, (top + bottom) / 2f)
            }
        }
        if (node != null) {
            val rect = Rect()
            node.getBoundsInScreen(rect)
            if (!rect.isEmpty) {
                return Pair(rect.exactCenterX(), rect.exactCenterY())
            }
        }
        return null
    }

    private fun actionResult(
        ok: Boolean,
        error: String?,
        startMs: Long,
        usedFallback: Boolean,
    ): Map<String, Any?> {
        return hashMapOf(
            "schemaVersion" to 1,
            "ok" to ok,
            "error" to error,
            "durationMs" to (SystemClock.elapsedRealtime() - startMs).toInt(),
            "usedFallbackGesture" to usedFallback,
        )
    }

    private fun getScreenDimensions(): Pair<Int, Int> {
        val wm = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
        if (wm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = wm.currentWindowMetrics.bounds
            return Pair(bounds.width(), bounds.height())
        }
        val dm = resources.displayMetrics
        return Pair(dm.widthPixels, dm.heightPixels)
    }

    private fun emitEvent(
        type: String,
        pkg: String,
        screenName: String,
        message: String,
        payload: Map<String, Any?> = emptyMap(),
    ) {
        val listener = eventListener ?: return
        val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }.format(Date())
        mainHandler.post {
            listener.invoke(
                hashMapOf(
                    "schemaVersion" to 1,
                    "type" to type,
                    "timestamp" to iso,
                    "packageName" to pkg,
                    "screenName" to screenName,
                    "message" to message,
                    "payload" to payload,
                )
            )
        }
    }
}
