package com.vibekit.vibekit_ai

import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewOutlineProvider
import android.view.WindowInsets
import android.view.WindowManager
import android.view.WindowManager.LayoutParams
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.Toast
import kotlin.math.abs
import kotlin.math.roundToInt

// An IME only runs when selected. Keep this opt-in overlay independent of the
// chosen keyboard. It owns one small native window and no Flutter engine.
class QuickChatBubbleService : Service() {
    companion object {
        private const val CHANNEL = "quick_chat_bubble"
        private const val STOP = "stop_bubble"
        private var current: QuickChatBubbleService? = null
        val running get() = current != null
        var onStateChanged: ((Boolean) -> Unit)? = null

        fun setPanelVisible(visible: Boolean) {
            current?.apply {
                panelVisible = visible
                updateVisibility()
            }
        }
    }

    private val windows by lazy { getSystemService(WindowManager::class.java) }
    private val position by lazy { getSharedPreferences(CHANNEL, MODE_PRIVATE) }
    private lateinit var bubble: ImageButton
    private lateinit var params: LayoutParams
    private var panelVisible = false
    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            updateVisibility()
        }
    }
    private val permissionListener = AppOpsManager.OnOpChangedListener { _, _ ->
        bubble.post {
            if (!Settings.canDrawOverlays(this)) stopSelf()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP || !Settings.canDrawOverlays(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (current == null) {
            try {
                startForeground(2011, notification())
                createBubble()
                current = this
                updateVisibility()
                onStateChanged?.invoke(true)
            } catch (_: RuntimeException) {
                Toast.makeText(this, R.string.bubble_error, Toast.LENGTH_LONG).show()
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    private fun notification(): Notification {
        val stop = PendingIntent.getService(this, 0,
            Intent(this, QuickChatBubbleService::class.java).setAction(STOP),
            PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.quick_bubble),
                    NotificationManager.IMPORTANCE_LOW))
            Notification.Builder(this, CHANNEL)
        } else Notification.Builder(this)
        return builder.setSmallIcon(R.drawable.ic_quick_chat)
            .setContentTitle(getString(R.string.quick_bubble))
            .setContentText(getString(R.string.bubble_hint))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(R.drawable.ic_quick_chat, getString(R.string.stop_bubble), stop)
            .build()
    }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).roundToInt()

    @Suppress("DEPRECATION")
    private fun createBubble() {
        val type = if (Build.VERSION.SDK_INT >= 26) LayoutParams.TYPE_APPLICATION_OVERLAY
                   else LayoutParams.TYPE_PHONE
        params = LayoutParams(dp(48), dp(48), type,
            LayoutParams.FLAG_NOT_FOCUSABLE or LayoutParams.FLAG_ALT_FOCUSABLE_IM or
                LayoutParams.FLAG_NOT_TOUCH_MODAL, PixelFormat.TRANSLUCENT).apply {
            gravity = Gravity.BOTTOM or Gravity.RIGHT
            // Let the window manager follow the IME edge without polling or
            // inspecting the foreground app. Fall back to the screen edge.
            if (Build.VERSION.SDK_INT >= 30) {
                fitInsetsTypes = WindowInsets.Type.systemBars() or
                    WindowInsets.Type.displayCutout() or WindowInsets.Type.ime()
            } else {
                softInputMode = LayoutParams.SOFT_INPUT_ADJUST_RESIZE
            }
        }
        restorePosition()
        bubble = ImageButton(this).apply {
            contentDescription = getString(R.string.quick_reply)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(0xffe1ebff.toInt())
            }
            setImageResource(R.mipmap.ic_launcher)
            scaleType = ImageView.ScaleType.CENTER_CROP
            val rim = dp(2)
            setPadding(rim, rim, rim, rim)
            outlineProvider = ViewOutlineProvider.BACKGROUND
            clipToOutline = true
            setOnClickListener {
                if (Settings.canDrawOverlays(context)) QuickReplyActivity.open(context)
                else stopSelf()
            }
        }
        installDragHandler()
        windows.addView(bubble, params)
        registerReceiver(screenReceiver, IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
        })
        getSystemService(AppOpsManager::class.java).startWatchingMode(
            AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, packageName, permissionListener)
    }

    private fun updateVisibility() {
        val locked = getSystemService(KeyguardManager::class.java).isKeyguardLocked
        val awake = getSystemService(PowerManager::class.java).isInteractive
        bubble.visibility = if (!panelVisible && awake && !locked) View.VISIBLE else View.GONE
    }

    private fun restorePosition() {
        val metrics = resources.displayMetrics
        params.x = (position.getFloat("x", 0f) * (metrics.widthPixels - params.width))
            .roundToInt().coerceAtLeast(dp(8))
        params.y = (position.getFloat("y", 0f) * (metrics.heightPixels - params.height))
            .roundToInt().coerceAtLeast(dp(10))
    }

    private fun installDragHandler() {
        val slop = ViewConfiguration.get(this).scaledTouchSlop
        var startX = 0f
        var startY = 0f
        var oldX = 0
        var oldY = 0
        var dragging = false
        bubble.setOnTouchListener { view, event ->
            val metrics = resources.displayMetrics
            val width = (metrics.widthPixels - params.width).coerceAtLeast(1)
            val height = (metrics.heightPixels - params.height).coerceAtLeast(1)
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startX = event.rawX
                    startY = event.rawY
                    oldX = params.x
                    oldY = params.y
                    dragging = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = startX - event.rawX
                    val dy = startY - event.rawY
                    if (abs(dx) > slop || abs(dy) > slop) dragging = true
                    if (dragging) {
                        params.x = (oldX + dx.roundToInt()).coerceIn(0, width)
                        params.y = (oldY + dy.roundToInt()).coerceIn(0, height)
                        windows.updateViewLayout(view, params)
                    }
                }
                MotionEvent.ACTION_UP -> {
                    if (!dragging) view.performClick()
                    else position.edit()
                        .putFloat("x", params.x.toFloat() / width)
                        .putFloat("y", params.y.toFloat() / height).apply()
                }
            }
            true
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (current == this) {
            restorePosition()
            windows.updateViewLayout(bubble, params)
        }
    }

    override fun onDestroy() {
        if (current == this) current = null
        if (::bubble.isInitialized && bubble.isAttachedToWindow) windows.removeView(bubble)
        getSystemService(AppOpsManager::class.java).stopWatchingMode(permissionListener)
        if (::bubble.isInitialized) runCatching { unregisterReceiver(screenReceiver) }
        stopForeground(STOP_FOREGROUND_REMOVE)
        onStateChanged?.invoke(false)
        super.onDestroy()
    }
}
