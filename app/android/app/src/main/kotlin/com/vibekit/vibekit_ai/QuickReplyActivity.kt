package com.vibekit.vibekit_ai

import android.app.Activity
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Only the explicitly selected text crosses into the private Flutter activity.
// Forward Android's result token so editable selections can be replaced.
class ProcessTextActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val text = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)
        if (intent.action == Intent.ACTION_PROCESS_TEXT && !text.isNullOrBlank()) {
            startActivity(Intent(this, QuickReplyActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_FORWARD_RESULT)
                putExtra(Intent.EXTRA_PROCESS_TEXT, text.take(4096).toString())
                putExtra(Intent.EXTRA_PROCESS_TEXT_READONLY,
                    intent.getBooleanExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, true))
            })
        }
        finish()
    }
}

class QuickReplyActivity : FlutterActivity() {
    companion object {
        fun open(context: Context) {
            context.startActivity(Intent(context, QuickReplyActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_MULTIPLE_TASK or
                    Intent.FLAG_ACTIVITY_NO_HISTORY)
            })
        }
    }

    private var pendingInput: MethodChannel.Result? = null
    private var inputDelivered = false
    private val canInsert get() = intent.hasExtra(Intent.EXTRA_PROCESS_TEXT) &&
        !intent.getBooleanExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, true) && callingActivity != null

    override fun getDartEntrypointFunctionName() = "quickReplyMain"
    override fun getBackgroundMode() = BackgroundMode.transparent

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun onStart() {
        super.onStart()
        QuickChatBubbleService.setPanelVisible(true)
    }

    override fun onStop() {
        QuickChatBubbleService.setPanelVisible(false)
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "com.vibekit.vibekit_ai/quick_reply").setMethodCallHandler { call, result ->
            when (call.method) {
                "initialInput" -> {
                    if (inputDelivered || pendingInput != null) {
                        result.error("already_read", "Input already requested", null)
                    } else {
                        pendingInput = result
                        deliverInputWhenFocused()
                    }
                }
                "insert" -> {
                    val reply = call.arguments as? String
                    if (!canInsert || reply.isNullOrBlank()) {
                        result.error("read_only", "Selection cannot be replaced", null)
                    } else {
                        setResult(RESULT_OK, Intent().putExtra(Intent.EXTRA_PROCESS_TEXT, reply))
                        result.success(null)
                        finish()
                    }
                }
                "close" -> {
                    result.success(null)
                    finish()
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) deliverInputWhenFocused()
    }

    private fun deliverInputWhenFocused() {
        val result = pendingInput ?: return
        if (!hasWindowFocus()) return
        pendingInput = null
        inputDelivered = true
        val selection = intent.getStringExtra(Intent.EXTRA_PROCESS_TEXT)
        val message = selection ?: try {
            val clipboard = getSystemService(ClipboardManager::class.java)
            val clip = clipboard.primaryClip
            if (clip == null || clip.itemCount == 0 ||
                clip.description.extras?.getBoolean("android.content.extra.IS_SENSITIVE") == true
            ) "" else clip.getItemAt(0).text?.take(4096)?.toString().orEmpty()
        } catch (_: SecurityException) {
            ""
        }
        result.success(mapOf("message" to message, "canInsert" to canInsert))
    }
}
