package com.smoothoperator.testpilot

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.SystemClock
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Floating `TYPE_ACCESSIBILITY_OVERLAY` pill with a native Stop button so
 * the tester can halt a session from inside any target app.
 */
class OverlayController(
    private val service: AccessibilityService,
    private val onStopTapped: () -> Unit,
) {
    private val windowManager =
        service.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var overlayView: View? = null

    fun show(targetLabel: String) {
        if (overlayView != null) return

        val density = service.resources.displayMetrics.density
        val padH = (12 * density).toInt()
        val padV = (8 * density).toInt()

        val container = LinearLayout(service).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(padH, padV, padH, padV)
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#E616181D"))
                cornerRadius = 24 * density
                setStroke((1 * density).toInt(), Color.parseColor("#FFF5C400"))
            }
        }

        val label = TextView(service).apply {
            text = "TP · ${targetLabel.take(12)}  "
            setTextColor(Color.WHITE)
            textSize = 12f
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        val stopBtn = TextView(service).apply {
            text = "STOP"
            setTextColor(Color.parseColor("#FF16181D"))
            textSize = 11f
            setPadding((8 * density).toInt(), (4 * density).toInt(), (8 * density).toInt(), (4 * density).toInt())
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#FFF5C400"))
                cornerRadius = 12 * density
            }
            setOnClickListener { onStopTapped() }
        }

        container.addView(label)
        container.addView(stopBtn)

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = (12 * density).toInt()
            // Below the header, so it does not cover status text.
            y = (service.resources.displayMetrics.heightPixels * 0.6).toInt()
        }

        var initialY = 0
        var initialTouchY = 0f
        container.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialY = params.y
                    initialTouchY = event.rawY
                    false
                }
                MotionEvent.ACTION_MOVE -> {
                    params.y = initialY + (event.rawY - initialTouchY).toInt()
                    try {
                        windowManager.updateViewLayout(container, params)
                    } catch (_: Throwable) {}
                    true
                }
                else -> false
            }
        }

        try {
            windowManager.addView(container, params)
            overlayView = container
        } catch (_: Throwable) {
            overlayView = null
        }
    }

    /**
     * Runs [tap] with the bubble out of the way if it covers that point, so a
     * tap by position never presses STOP. Main thread only: remove and add are
     * immediate there, a flag change would wait for the blocked looper.
     */
    fun <T> letThrough(x: Float, y: Float, tap: () -> T): T {
        val view = overlayView ?: return tap()
        val at = IntArray(2).also { view.getLocationOnScreen(it) }
        val covers = x >= at[0] && x <= at[0] + view.width &&
            y >= at[1] && y <= at[1] + view.height
        if (!covers) return tap()
        val params = view.layoutParams
        windowManager.removeViewImmediate(view)
        // ponytail: fixed wait for the input system to drop the window.
        SystemClock.sleep(100L)
        try {
            return tap()
        } finally {
            try {
                windowManager.addView(view, params)
            } catch (_: Throwable) {
                overlayView = null
            }
        }
    }

    fun hide() {
        val view = overlayView ?: return
        overlayView = null
        try {
            windowManager.removeView(view)
        } catch (_: Throwable) {}
    }
}
