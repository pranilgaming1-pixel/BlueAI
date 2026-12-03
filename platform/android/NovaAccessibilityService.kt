package com.bluetune.bluetune

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Screen-reading foundation for NOVA. The service is inactive until the user
 * explicitly enables it in Android Accessibility settings. Screen contents
 * are returned only on an explicit request from the app; this class does not
 * transmit data or perform taps, typing, or other actions.
 */
class NovaAccessibilityService : AccessibilityService() {
    companion object {
        @Volatile
        var instance: NovaAccessibilityService? = null
            private set

        private const val MAX_NODES = 100
        private const val MAX_DEPTH = 12
        private const val MAX_LABEL_LENGTH = 180
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Deliberately passive: inspect the active screen only when requested.
    }

    override fun onInterrupt() {
        // No ongoing action to interrupt.
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    fun screenSummary(): String {
        val root = rootInActiveWindow ?: return "No readable app content is available."
        val lines = mutableListOf<String>()
        appendVisibleNodes(root, lines, 0)
        root.recycle()
        return if (lines.isEmpty()) {
            "The current screen has no readable text controls."
        } else {
            lines.joinToString("\n")
        }
    }

    private fun appendVisibleNodes(
        node: AccessibilityNodeInfo,
        output: MutableList<String>,
        depth: Int
    ) {
        if (output.size >= MAX_NODES || depth > MAX_DEPTH || !node.isVisibleToUser) return

        val className = node.className?.toString()?.substringAfterLast('.') ?: "View"
        val isEditable = className.contains("EditText", ignoreCase = true)
        val label = when {
            node.isPassword || isEditable -> null
            !node.text.isNullOrBlank() -> node.text.toString()
            !node.contentDescription.isNullOrBlank() -> node.contentDescription.toString()
            else -> null
        }

        if (label != null) {
            val safeLabel = label.replace('\n', ' ').take(MAX_LABEL_LENGTH)
            val flags = buildList {
                if (node.isClickable) add("clickable")
                if (node.isScrollable) add("scrollable")
                if (node.isCheckable) add("checkable")
            }
            val indent = "  ".repeat(depth.coerceAtMost(4))
            output.add(indent + className + ": " + safeLabel +
                if (flags.isEmpty()) "" else " (" + flags.joinToString(", ") + ")")
        }

        for (index in 0 until node.childCount) {
            if (output.size >= MAX_NODES) break
            node.getChild(index)?.let { child ->
                appendVisibleNodes(child, output, depth + 1)
                child.recycle()
            }
        }
    }
}
