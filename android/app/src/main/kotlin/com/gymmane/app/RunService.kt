package com.gymmane.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import io.flutter.plugin.common.MethodChannel

class RunService : Service() {
    companion object {
        private const val ID = 1004
        private const val CHANNEL = "run_v1"
        private const val ACTION_START = "com.gymmane.app.RUN_START"
        private const val ACTION_STOP = "com.gymmane.app.RUN_STOP"
        private const val ACTION_PAUSE = "com.gymmane.app.RUN_PAUSE"
        private const val ACTION_RESUME = "com.gymmane.app.RUN_RESUME"
        private const val ACTION_LAP = "com.gymmane.app.RUN_LAP"
        private const val ACTION_FINISH = "com.gymmane.app.RUN_FINISH"

        var dart: MethodChannel? = null
        private var app: Context? = null
        private var last: Map<Any?, Any?> = emptyMap<Any?, Any?>()
        private var running = false
        private var instance: RunService? = null

        private fun canForeground(ctx: Context): Boolean =
            ctx.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
                ctx.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

        fun start(ctx: Context, arguments: Map<*, *>) {
            app = ctx.applicationContext
            last = arguments.toMap()
            val intent = Intent(ctx, RunService::class.java).setAction(ACTION_START)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && canForeground(ctx)) {
                ctx.startForegroundService(intent)
            } else {
                ctx.startService(intent)
            }
        }

        fun update(ctx: Context, arguments: Map<*, *>) {
            app = ctx.applicationContext
            val merged = last.toMutableMap()
            arguments.forEach { (key, value) -> merged[key] = value }
            last = merged
            if (!running) return
            val service = instance ?: return
            service.enterForeground(ctx.applicationContext)
            render(ctx.applicationContext, last)
        }

        fun stop(ctx: Context) {
            instance?.releaseWake()
            running = false
            last = emptyMap<Any?, Any?>()
            val nm = ctx.getSystemService(NotificationManager::class.java)
            nm?.cancel(ID)
            ctx.stopService(Intent(ctx, RunService::class.java))
        }

        private fun render(ctx: Context, a: Map<*, *>) {
            val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
            ensureChannel(ctx, nm)

            val title = a["title"] as? String ?: "Miles & Metal"
            val detail = a["detail"] as? String ?: ""
            val paused = a["paused"] as? Boolean ?: false
            val actionLabel = (if (paused) a["resume"] else a["pause"]) as? String ?: ""
            val lapLabel = a["lap"] as? String ?: ""
            val stopLabel = a["stop"] as? String ?: ""

            val open = PendingIntent.getActivity(
                ctx,
                0,
                Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(ctx, CHANNEL)
            } else {
                Notification.Builder(ctx).setPriority(Notification.PRIORITY_LOW)
            }

            builder
                .setSmallIcon(R.drawable.ic_stat_gymmane)
                .setContentTitle(title)
                .setContentText(detail)
                .setContentIntent(open)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(Notification.CATEGORY_WORKOUT)
                .setVisibility(Notification.VISIBILITY_PUBLIC)

            if (actionLabel.isNotEmpty()) {
                builder.addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(ctx, R.drawable.ic_stat_gymmane),
                        actionLabel,
                        action(ctx, if (paused) ACTION_RESUME else ACTION_PAUSE, 1),
                    ).build(),
                )
            }
            if (lapLabel.isNotEmpty()) {
                builder.addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(ctx, R.drawable.ic_stat_gymmane),
                        lapLabel,
                        action(ctx, ACTION_LAP, 3),
                    ).build(),
                )
            }
            if (stopLabel.isNotEmpty()) {
                builder.addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(ctx, R.drawable.ic_stat_gymmane),
                        stopLabel,
                        action(ctx, ACTION_FINISH, 2),
                    ).build(),
                )
            }

            nm.notify(ID, builder.build())
        }

        private fun action(ctx: Context, action: String, code: Int): PendingIntent = PendingIntent.getService(
            ctx,
            code,
            Intent(ctx, RunService::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        private fun ensureChannel(ctx: Context, nm: NotificationManager) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            if (nm.getNotificationChannel(CHANNEL) != null) return
            val channel = NotificationChannel(CHANNEL, "Runs", NotificationManager.IMPORTANCE_LOW)
            channel.setShowBadge(false)
            channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(channel)
        }
    }

    private var foreground = false
    private var wake: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> begin()
            null -> if (running) begin()
            ACTION_PAUSE -> dart?.invokeMethod("action", "pause")
            ACTION_RESUME -> dart?.invokeMethod("action", "resume")
            ACTION_LAP -> dart?.invokeMethod("action", "lap")
            ACTION_FINISH -> dart?.invokeMethod("action", "stop")
            ACTION_STOP -> stopSelf()
        }
        return START_STICKY
    }

    private fun begin() {
        running = true
        holdWake(this)
        enterForeground(this)
        render(this, last)
    }

    private fun holdWake(ctx: Context) {
        if (wake != null) return
        val power = ctx.getSystemService(PowerManager::class.java) ?: return
        wake = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "GymMane:run").apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    fun releaseWake() {
        val lock = wake ?: return
        if (lock.isHeld) lock.release()
        wake = null
    }

    private fun enterForeground(ctx: Context): Boolean {
        if (foreground) return true
        if (!canForeground(ctx)) return false
        val nm = ctx.getSystemService(NotificationManager::class.java) ?: return false
        ensureChannel(ctx, nm)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(ID, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(ID, notification())
            }
            foreground = true
            true
        } catch (e: SecurityException) {
            false
        }
    }

    override fun onDestroy() {
        releaseWake()
        running = false
        foreground = false
        instance = null
        super.onDestroy()
    }

    private fun notification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_gymmane)
            .setContentTitle(last["title"] as? String ?: "Miles & Metal")
            .setContentText(last["detail"] as? String ?: "")
            .setOngoing(true)
            .build()
    }
}
