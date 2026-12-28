package chat.fivemin.app.timer

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.MainActivity
import chat.fivemin.app.R
import kotlin.math.max

/**
 * Start / pause / resume / reset that works without the Compose UI.
 * Used by notification actions, the Quick Settings tile, and widgets.
 */
object TimerController {
    const val DEFAULT_SCENE_ID = "toilet"

    fun startCurrent(
        context: Context,
        remainMs: Long,
        totalMs: Long,
        sceneId: String,
        sceneName: String,
    ) {
        val remain = max(0L, remainMs)
        if (remain <= 0L) return
        val endAt = System.currentTimeMillis() + remain
        startRunning(context, endAt, remain, totalMs, sceneId, sceneName)
        TimerBus.publish(TimerBus.Command.STARTED)
    }

    fun startScene(context: Context, sceneId: String): Boolean {
        val app = context.applicationContext
        val prefs = FiveMinApp.instance.prefs
        if (!prefs.privacyAccepted) return false
        val catalog = FiveMinApp.instance.catalog
        val custom = prefs.customScenes().firstOrNull { it.id == sceneId }
        val builtIn = catalog.scenes.find { it.id == sceneId }
        val totalMin = custom?.min ?: builtIn?.min ?: return false
        val totalMs = totalMin.coerceAtLeast(1) * 60_000L
        val locale = FiveMinApp.instance.i18n.resolveInitial().let { code ->
            FiveMinApp.instance.i18n.resolve(prefs.locale) ?: code
        }
        val sceneName = when {
            custom != null -> custom.name
            builtIn != null -> catalog.t(locale, builtIn.titleKey)
            else -> catalog.t(locale, "sceneToiletTitle")
        }
        startRunning(app, System.currentTimeMillis() + totalMs, totalMs, totalMs, sceneId, sceneName)
        TimerBus.publish(TimerBus.Command.STARTED)
        return true
    }

    fun pause(context: Context): Boolean {
        val app = context.applicationContext
        val session = TimerSessionStore.read(app)
        if (!session.running) return false
        val remain = session.remainNow()
        TimerScheduler.cancel(app)
        TimerForegroundService.stop(app)
        if (remain <= 0L) {
            TimerSessionStore.clear(app)
            cancelPausedNotification(app)
            TimerSurfaces.requestUpdate(app)
            TimerBus.publish(TimerBus.Command.RESET)
            return true
        }
        TimerSessionStore.savePaused(app, remain, session.totalMs, session.sceneId)
        showPausedNotification(app, remain, session.totalMs)
        TimerSurfaces.requestUpdate(app)
        TimerBus.publish(TimerBus.Command.PAUSED)
        return true
    }

    fun resume(context: Context): Boolean {
        val app = context.applicationContext
        if (!FiveMinApp.instance.prefs.privacyAccepted) return false
        val session = TimerSessionStore.read(app)
        if (!session.paused || session.remainMs <= 0L) return false
        val sceneName = sceneNameFor(session.sceneId)
        startRunning(
            app,
            System.currentTimeMillis() + session.remainMs,
            session.remainMs,
            session.totalMs,
            session.sceneId,
            sceneName,
        )
        TimerBus.publish(TimerBus.Command.RESUMED)
        return true
    }

    fun reset(context: Context) {
        val app = context.applicationContext
        TimerScheduler.cancel(app)
        TimerForegroundService.stop(app)
        TimerSessionStore.clear(app)
        cancelPausedNotification(app)
        TimerSurfaces.requestUpdate(app)
        TimerBus.publish(TimerBus.Command.RESET)
    }

    fun toggleFromTile(context: Context): Boolean {
        val session = TimerSessionStore.read(context)
        return when {
            session.running -> pause(context)
            session.paused -> resume(context)
            else -> startScene(context, DEFAULT_SCENE_ID)
        }
    }

    fun restoreForegroundIfNeeded(context: Context) {
        val app = context.applicationContext
        val session = TimerSessionStore.read(app)
        if (session.running && session.remainNow() > 0L) {
            TimerForegroundService.start(
                app,
                session.endAt,
                formatRemain(session.remainNow()),
                session.totalMs,
            )
            TimerSurfaces.requestUpdate(app)
        } else if (session.paused && session.remainMs > 0L) {
            showPausedNotification(app, session.remainMs, session.totalMs)
            TimerSurfaces.requestUpdate(app)
        } else if (session.active) {
            TimerSessionStore.clear(app)
        }
    }

    fun formatRemain(ms: Long): String {
        val totalSec = ((ms + 999L) / 1000L).coerceAtLeast(0L)
        val m = totalSec / 60L
        val s = totalSec % 60L
        return String.format(java.util.Locale.US, "%02d:%02d", m, s)
    }

    private fun startRunning(
        context: Context,
        endAt: Long,
        remainMs: Long,
        totalMs: Long,
        sceneId: String,
        sceneName: String,
    ) {
        val app = context.applicationContext
        cancelPausedNotification(app)
        TimerSessionStore.saveRunning(app, endAt, remainMs, totalMs, sceneId)
        TimerScheduler.scheduleExact(app, endAt, totalMs, sceneName, sceneId)
        TimerForegroundService.start(app, endAt, formatRemain(remainMs), totalMs)
        TimerSurfaces.requestUpdate(app)
    }

    private fun sceneNameFor(sceneId: String): String {
        val prefs = FiveMinApp.instance.prefs
        val catalog = FiveMinApp.instance.catalog
        val locale = FiveMinApp.instance.i18n.resolveInitial().let { code ->
            FiveMinApp.instance.i18n.resolve(prefs.locale) ?: code
        }
        prefs.customScenes().firstOrNull { it.id == sceneId }?.name?.let { return it }
        val builtIn = catalog.scenes.find { it.id == sceneId }
        return if (builtIn != null) catalog.t(locale, builtIn.titleKey) else catalog.t(locale, "sceneToiletTitle")
    }

    fun showPausedNotification(context: Context, remainMs: Long, totalMs: Long) {
        val launch = PendingIntent.getActivity(
            context,
            2004,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val remainText = formatRemain(remainMs)
        val publicVersion = NotificationCompat.Builder(context, FiveMinApp.CHANNEL_TIMER)
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setContentTitle(context.getString(R.string.app_name))
            .setContentText(context.getString(R.string.notif_paused))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .build()
        val builder = NotificationCompat.Builder(context, FiveMinApp.CHANNEL_TIMER)
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setContentTitle(context.getString(R.string.app_name))
            .setContentText("${context.getString(R.string.notif_paused)} · $remainText")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(launch)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPublicVersion(publicVersion)
            .addAction(
                R.drawable.ic_stat_timer,
                context.getString(R.string.action_resume),
                TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_RESUME, 2102),
            )
            .addAction(
                R.drawable.ic_stat_timer,
                context.getString(R.string.action_reset),
                TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_RESET, 2103),
            )
        if (totalMs > 0L) {
            val max = totalMs.toInt().coerceAtLeast(1)
            val progress = (totalMs - remainMs).coerceIn(0L, totalMs).toInt()
            builder.setProgress(max, progress, false)
        }
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        nm.notify(TimerForegroundService.NOTIF_ID, builder.build())
    }

    fun cancelPausedNotification(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        nm.cancel(TimerForegroundService.NOTIF_ID)
    }
}
