package chat.fivemin.app.timer

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.MainActivity
import chat.fivemin.app.R
import kotlin.math.max

class TimerForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val tick = object : Runnable {
        override fun run() {
            val endAt = lastEndAt
            if (endAt <= 0L) return
            val remain = max(0L, endAt - System.currentTimeMillis())
            if (remain <= 0L) return
            update(this@TimerForegroundService, TimerController.formatRemain(remain), endAt, lastTotalMs)
            TimerSurfaces.requestUpdate(this@TimerForegroundService)
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val remainText = intent?.getStringExtra(EXTRA_REMAIN_TEXT) ?: "--:--"
        var endAt = intent?.getLongExtra(EXTRA_END_AT, 0L) ?: 0L
        var totalMs = intent?.getLongExtra(EXTRA_TOTAL_MS, 0L) ?: 0L
        if (endAt <= 0L) {
            val session = TimerSessionStore.read(this)
            if (session.running && session.remainNow() > 0L) {
                endAt = session.endAt
                totalMs = session.totalMs
            }
        }
        if (endAt > 0L) lastEndAt = endAt
        if (totalMs > 0L) lastTotalMs = totalMs
        val notification = buildNotification(this, remainText, lastEndAt, lastTotalMs)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(NOTIF_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(NOTIF_ID, notification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "startForeground failed", e)
            // Last resort: still try without typed FGS so process doesn't die mid-start
            try {
                startForeground(NOTIF_ID, notification)
            } catch (e2: Exception) {
                Log.e(TAG, "startForeground fallback failed", e2)
                stopSelf()
                return START_NOT_STICKY
            }
        }
        handler.removeCallbacks(tick)
        handler.postDelayed(tick, 1000L)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        super.onDestroy()
    }

    companion object {
        private const val TAG = "TimerFgs"
        const val NOTIF_ID = 1001
        const val EXTRA_END_AT = "end_at"
        const val EXTRA_TOTAL_MS = "total_ms"
        const val EXTRA_REMAIN_TEXT = "remain_text"

        @Volatile private var lastEndAt: Long = 0L
        @Volatile private var lastTotalMs: Long = 0L

        /** End timestamp of the running timer, or 0 when idle — used by the home widget. */
        fun currentEndAt(): Long = lastEndAt

        fun start(context: Context, endAt: Long, remainText: String, totalMs: Long = 0L) {
            lastEndAt = endAt
            if (totalMs > 0L) lastTotalMs = totalMs
            val intent = Intent(context, TimerForegroundService::class.java).apply {
                putExtra(EXTRA_END_AT, endAt)
                putExtra(EXTRA_TOTAL_MS, lastTotalMs)
                putExtra(EXTRA_REMAIN_TEXT, remainText)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                Log.e(TAG, "startForegroundService failed", e)
            }
        }

        /** Update running notification without re-starting the FGS. */
        fun update(context: Context, remainText: String, endAt: Long = lastEndAt, totalMs: Long = lastTotalMs) {
            try {
                if (endAt > 0L) lastEndAt = endAt
                if (totalMs > 0L) lastTotalMs = totalMs
                val nm = context.getSystemService(NotificationManager::class.java) ?: return
                nm.notify(NOTIF_ID, buildNotification(context, remainText, lastEndAt, lastTotalMs))
            } catch (e: Exception) {
                Log.e(TAG, "update notification failed", e)
            }
        }

        fun stop(context: Context) {
            try {
                lastEndAt = 0L
                lastTotalMs = 0L
                context.stopService(Intent(context, TimerForegroundService::class.java))
            } catch (e: Exception) {
                Log.e(TAG, "stopService failed", e)
            }
        }

        private fun buildNotification(
            context: Context,
            remainText: String,
            endAt: Long,
            totalMs: Long,
        ): Notification {
            val launch = PendingIntent.getActivity(
                context,
                2002,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val publicVersion = NotificationCompat.Builder(context, FiveMinApp.CHANNEL_TIMER)
                .setSmallIcon(R.drawable.ic_stat_timer)
                .setContentTitle(context.getString(R.string.app_name))
                .setContentText(context.getString(R.string.notif_running))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .setShowWhen(endAt > 0L)
                .setWhen(if (endAt > 0L) endAt else System.currentTimeMillis())
                .setUsesChronometer(endAt > 0L)
                .setChronometerCountDown(endAt > 0L)
                .build()
            val builder = NotificationCompat.Builder(context, FiveMinApp.CHANNEL_TIMER)
                .setSmallIcon(R.drawable.ic_stat_timer)
                .setContentTitle(context.getString(R.string.app_name))
                .setContentText(context.getString(R.string.notif_running))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setContentIntent(launch)
                .setSilent(true)
                .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setPublicVersion(publicVersion)
                .addAction(
                    R.drawable.ic_stat_timer,
                    context.getString(R.string.action_pause),
                    TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_PAUSE, 2101),
                )
                .addAction(
                    R.drawable.ic_stat_timer,
                    context.getString(R.string.action_reset),
                    TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_RESET, 2103),
                )
            if (endAt > 0L) {
                builder
                    .setShowWhen(true)
                    .setWhen(endAt)
                    .setUsesChronometer(true)
                    .setChronometerCountDown(true)
            } else {
                builder.setContentText("${context.getString(R.string.notif_running)} · $remainText")
            }
            if (totalMs > 0L && endAt > 0L) {
                val remain = max(0L, endAt - System.currentTimeMillis())
                val max = totalMs.toInt().coerceAtLeast(1)
                val progress = (totalMs - remain).coerceIn(0L, totalMs).toInt()
                builder.setProgress(max, progress, false)
            }
            return builder.build()
        }
    }
}
