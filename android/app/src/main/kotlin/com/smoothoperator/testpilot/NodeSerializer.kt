package com.smoothoperator.testpilot

import android.graphics.Rect
import android.os.Build
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Serializes an [AccessibilityNodeInfo] hierarchy into the compact
 * `screen_snapshot_v1` format while caching node references by `nodeId`.
 */
object NodeSerializer {

    private const val MAX_DEPTH = 40
    private const val MAX_NODES = 600

    data class SnapshotResult(
        val nodes: List<Map<String, Any?>>,
        val nodeCache: Map<String, AccessibilityNodeInfo>,
    )

    fun serialize(
        roots: List<AccessibilityNodeInfo>,
        screenWidth: Int,
        screenHeight: Int,
    ): SnapshotResult {
        val serialized = ArrayList<Map<String, Any?>>()
        val cache = HashMap<String, AccessibilityNodeInfo>()
        var counter = 0

        fun visit(node: AccessibilityNodeInfo?, depth: Int) {
            if (node == null || depth > MAX_DEPTH || serialized.size >= MAX_NODES) return
            if (!node.isVisibleToUser) return

            val bounds = Rect()
            node.getBoundsInScreen(bounds)
            val width = bounds.width()
            val height = bounds.height()
            val onScreen = width > 0 && height > 0 &&
                bounds.right > 0 && bounds.bottom > 0 &&
                bounds.left < screenWidth && bounds.top < screenHeight

            if (onScreen) {
                val text = node.text?.toString()?.take(120)
                val contentDesc = node.contentDescription?.toString()?.take(120)
                val hint = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    node.hintText?.toString()?.take(120)
                } else {
                    null
                }
                val isInteractive = node.isClickable ||
                    node.isLongClickable ||
                    node.isEditable ||
                    node.isCheckable ||
                    node.isScrollable
                val hasLabel = !text.isNullOrBlank() ||
                    !contentDesc.isNullOrBlank() ||
                    !hint.isNullOrBlank()

                if (isInteractive || hasLabel) {
                    counter += 1
                    val nodeId = "n_$counter"
                    cache[nodeId] = node
                    serialized.add(
                        hashMapOf(
                            "nodeId" to nodeId,
                            "className" to (node.className?.toString() ?: ""),
                            "resId" to node.viewIdResourceName,
                            "text" to text,
                            "contentDesc" to contentDesc,
                            "hint" to hint,
                            "bounds" to hashMapOf(
                                "left" to bounds.left,
                                "top" to bounds.top,
                                "right" to bounds.right,
                                "bottom" to bounds.bottom,
                            ),
                            "clickable" to node.isClickable,
                            "longClickable" to node.isLongClickable,
                            "editable" to node.isEditable,
                            "checkable" to node.isCheckable,
                            "checked" to node.isChecked,
                            "scrollable" to node.isScrollable,
                            "focused" to node.isFocused,
                            "enabled" to node.isEnabled,
                            "visible" to node.isVisibleToUser,
                        )
                    )
                }
            }

            for (i in 0 until node.childCount) {
                if (serialized.size >= MAX_NODES) break
                visit(node.getChild(i), depth + 1)
            }
        }

        for (root in roots) {
            if (serialized.size >= MAX_NODES) break
            visit(root, 0)
        }

        return SnapshotResult(nodes = serialized, nodeCache = cache)
    }
}
