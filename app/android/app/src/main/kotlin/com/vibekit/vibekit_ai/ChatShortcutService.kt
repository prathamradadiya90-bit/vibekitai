package com.vibekit.vibekit_ai

import android.content.Intent
import android.inputmethodservice.InputMethodService
import android.os.Build
import android.view.View
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.LinearLayout
import kotlin.math.roundToInt

class ChatShortcutService : InputMethodService() {
    override fun onEvaluateFullscreenMode() = false

    override fun onCreateInputView(): View {
        val manager = getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager
        val inset = (12 * resources.displayMetrics.density).roundToInt()
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(inset, inset, inset, inset)
            addView(Button(context).apply {
                setText(R.string.quick_reply)
                isAllCaps = false
                val icon = getDrawable(R.mipmap.ic_launcher)
                icon?.setBounds(0, 0, inset * 3, inset * 3)
                setCompoundDrawablesRelative(icon, null, null, null)
                setOnClickListener {
                    QuickReplyActivity.open(this@ChatShortcutService)
                    restoreKeyboard(manager)
                }
            })
            addView(Button(context).apply {
                setText(R.string.open_replyvibe)
                isAllCaps = false
                setOnClickListener {
                    val launch = packageManager.getLaunchIntentForPackage(packageName)
                        ?: return@setOnClickListener
                    restoreKeyboard(manager)
                    startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
            })
            addView(Button(context).apply {
                setText(R.string.choose_keyboard)
                isAllCaps = false
                setOnClickListener { manager.showInputMethodPicker() }
            })
        }
    }

    @Suppress("DEPRECATION")
    private fun restoreKeyboard(manager: InputMethodManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            switchToPreviousInputMethod()
        } else {
            manager.switchToLastInputMethod(window.window?.attributes?.token)
        }
    }
}
