package com.vibekit.vibekit_ai

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.vibekit.vibekit_ai/share_intent"
    }

    private var pendingSharedText: String? = null
    private var shareChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Enable backward-compatible edge-to-edge display on Android 10-14 as well as 15+
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
        }
        extractSharedText(intent)?.let { text ->
            pendingSharedText = text
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bubble = MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.vibekit.vibekit_ai/bubble")
        QuickChatBubbleService.onStateChanged = { enabled ->
            bubble.invokeMethod("bubbleChanged", enabled)
        }
        bubble.setMethodCallHandler { call, result ->
            val service = Intent(this, QuickChatBubbleService::class.java)
            try {
                when (call.method) {
                    "status" -> {
                        val allowed = Settings.canDrawOverlays(this)
                        if (!allowed && QuickChatBubbleService.running) stopService(service)
                        result.success(mapOf("allowed" to allowed,
                            "enabled" to (allowed && QuickChatBubbleService.running)))
                    }
                    "openOverlaySettings" -> {
                        val settings = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName"))
                        try {
                            startActivity(settings)
                        } catch (_: android.content.ActivityNotFoundException) {
                            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
                        }
                        result.success(null)
                    }
                    "startBubble" -> {
                        if (!Settings.canDrawOverlays(this)) {
                            result.error("permission", "Overlay access is off", null)
                        } else {
                            if (Build.VERSION.SDK_INT >= 26) startForegroundService(service)
                            else startService(service)
                            result.success(null)
                        }
                    }
                    "stopBubble" -> {
                        stopService(service)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: RuntimeException) {
                result.error("unavailable", "Quick Chat Bubble is unavailable", null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.vibekit.vibekit_ai/keyboard").setMethodCallHandler { call, result ->
            if (call.method == "openKeyboardSettings") {
                try {
                    startActivity(Intent(android.provider.Settings.ACTION_INPUT_METHOD_SETTINGS))
                    result.success(null)
                } catch (e: android.content.ActivityNotFoundException) {
                    result.error("unavailable", "Keyboard settings unavailable", null)
                }
            } else {
                result.notImplemented()
            }
        }
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "getInitialSharedText") {
                    result.success(pendingSharedText)
                    pendingSharedText = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        QuickChatBubbleService.onStateChanged = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractSharedText(intent)?.let { text ->
            if (shareChannel != null) {
                shareChannel?.invokeMethod("onSharedText", text)
            } else {
                pendingSharedText = text
            }
        }
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent == null) return null
        if (intent.action == Intent.ACTION_SEND && intent.type?.startsWith("text/") == true) {
            return intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()?.takeIf { it.isNotEmpty() }
        }
        return null
    }
}
