package com.vibekit.vibekit_ai

import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Rational
import android.view.Window
import android.view.WindowManager
import android.widget.Toast
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Backward-compatible edge-to-edge helper for Android 8-16 (API 26-36).
 * Uses runtime transparency only below API 35 to avoid deprecated XML attributes
 * while keeping system bars and display cutouts consistent across OS versions.
 */
internal fun configureEdgeToEdge(window: Window) {
    WindowCompat.setDecorFitsSystemWindows(window, false)
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
    }
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        window.isNavigationBarContrastEnforced = false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            @Suppress("DEPRECATION")
            window.isStatusBarContrastEnforced = false
        }
    }
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        window.attributes = window.attributes.apply {
            layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        }
    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        window.attributes = window.attributes.apply {
            layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
    }
    val nightMask = window.context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
    val useDarkIcons = nightMask != Configuration.UI_MODE_NIGHT_YES
    WindowCompat.getInsetsController(window, window.decorView).apply {
        isAppearanceLightStatusBars = useDarkIcons
        isAppearanceLightNavigationBars = useDarkIcons
    }
}

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.vibekit.vibekit_ai/share_intent"
        private const val PIP_CHANNEL = "com.vibekit.vibekit_ai/pip"
        private const val MAX_PIP_TEXT_CHARS = 2000
    }

    private var pendingSharedText: String? = null
    private var shareChannel: MethodChannel? = null
    private var pipChannel: MethodChannel? = null
    private var pipCopyText: String = ""
    private var pipReceiverRegistered = false

    private val pipCopyAction get() = "${packageName}.ACTION_PIP_COPY"

    private val pipActionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action != pipCopyAction) return
            val text = pipCopyText.trim()
            if (text.isEmpty()) return
            try {
                val clipboard = getSystemService(ClipboardManager::class.java)
                clipboard?.setPrimaryClip(ClipData.newPlainText("ReplyVibe AI", text))
                // Android 13+ displays a native clipboard confirmation toast automatically
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                    Toast.makeText(context, "Reply copied", Toast.LENGTH_SHORT).show()
                }
            } catch (_: SecurityException) {
                // Ignore cleanly if clipboard access is restricted by OEM policy
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
        configureEdgeToEdge(window)
        registerPipReceiver()
        extractSharedText(intent)?.let { text ->
            pendingSharedText = text
        }
    }

    private fun registerPipReceiver() {
        if (pipReceiverRegistered || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val filter = IntentFilter(pipCopyAction)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(pipActionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(pipActionReceiver, filter)
        }
        pipReceiverRegistered = true
    }

    override fun onDestroy() {
        if (pipReceiverRegistered) {
            try {
                unregisterReceiver(pipActionReceiver)
            } catch (_: IllegalArgumentException) {
                // Already unregistered
            }
            pipReceiverRegistered = false
        }
        pipChannel?.setMethodCallHandler(null)
        pipChannel = null
        super.onDestroy()
    }

    private fun isPipSupported(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }

    private fun buildPipParams(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational(16, 9))

        if (pipCopyText.trim().isNotEmpty()) {
            val copyIntent = Intent(pipCopyAction).setPackage(packageName)
            val pendingIntent = PendingIntent.getBroadcast(
                this,
                1007,
                copyIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val icon = Icon.createWithResource(this, R.drawable.ic_pip_copy)
            val copyAction = RemoteAction(icon, "Copy", "Copy latest reply", pendingIntent)
            builder.setActions(listOf(copyAction))
        } else {
            builder.setActions(emptyList())
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(false)
            builder.setSeamlessResizeEnabled(true)
        }

        return builder.build()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.vibekit.vibekit_ai/keyboard").setMethodCallHandler { call, result ->
            if (call.method == "openKeyboardSettings") {
                try {
                    startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS))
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
        pipChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> result.success(isPipSupported())
                    "updatePipContent" -> {
                        val text = (call.argument<String>("text") ?: "").trim().take(MAX_PIP_TEXT_CHARS)
                        pipCopyText = text
                        if (isPipSupported() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && isInPictureInPictureMode) {
                            try {
                                setPictureInPictureParams(buildPipParams())
                            } catch (_: Exception) {
                                // Ignore transient OEM PiP update failures
                            }
                        }
                        result.success(null)
                    }
                    "enterPip" -> {
                        val incomingText = call.argument<String>("text")
                        if (incomingText != null) {
                            pipCopyText = incomingText.trim().take(MAX_PIP_TEXT_CHARS)
                        }
                        if (!isPipSupported() || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                            result.success(false)
                        } else if (isInPictureInPictureMode) {
                            result.success(true)
                        } else {
                            try {
                                result.success(enterPictureInPictureMode(buildPipParams()))
                            } catch (_: IllegalStateException) {
                                result.success(false)
                            } catch (_: SecurityException) {
                                result.success(false)
                            } catch (_: IllegalArgumentException) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipChannel?.invokeMethod("onPipModeChanged", isInPictureInPictureMode)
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
            return intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()?.takeIf { it.isNotEmpty() }
        }
        return null
    }
}
