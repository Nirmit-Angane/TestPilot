package com.smoothoperator.testpilot

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.accessibilityservice.GestureDescription
import android.content.ComponentName
import android.content.Context
import android.graphics.Path
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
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
            targetPackage = packageName?.takeIf { it.isNotBlank() }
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
    @Volatile
    private var lastEventTimestampMs: Long = 0L
    @Volatile
    private var lastForegroundPackage: String? = null
    @Volatile
    private var lastActivityName: String? = null

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        instance = null
        lastNodeCache.clear()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        instance = null
        lastNodeCache.clear()
        super.onDestroy()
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
        var currentPkg = targetPackage ?: ""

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
                if (rootPkg != packageName) {
                    if (currentPkg.isBlank()) currentPkg = rootPkg
                    roots.add(root)
                }
            }
        }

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
                if (node == null) {
                    ok = false
                    error = "Target editable node not found"
                } else {
                    node.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
                    val args = Bundle().apply {
                        putCharSequence(
                            AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
                            text,
                        )
                    }
                    ok = node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
                    if (!ok) error = "ACTION_SET_TEXT failed"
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

    fun tapAt(x: Float, y: Float): Boolean {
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
