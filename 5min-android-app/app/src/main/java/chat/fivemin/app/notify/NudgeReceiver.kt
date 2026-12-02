package chat.fivemin.app.notify

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.provider.Settings
import androidx.core.app.NotificationCompat
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.MainActivity
import chat.fivemin.app.R

/**
 * Fires the daily revisit nudge notification, then reschedules the next occurrence.
 * Skips the banner when the user already completed a session today.
 */
class NudgeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != NudgeScheduler.ACTION_NUDGE) return
        val appCtx = context.applicationContext
        val retention = try {
            FiveMinApp.instance.prefs.retention
        } catch (_: Exception) {
            return
        }
        if (!retention.nudgeEnabled) {
            NudgeScheduler.cancel(appCtx)
            return
        }
        val todayCount = try {
            FiveMinApp.instance.history.todayStats().first
        } catch (_: Exception) {
            0
        }
        if (retention.shouldShowInAppNudge(todayCount)) {
            showNotification(appCtx)
        }
        NudgeScheduler.reschedule(appCtx)
    }

    private fun showNotification(appCtx: Context) {
        val locale = try {
            val i18n = FiveMinApp.instance.i18n
            val saved = FiveMinApp.instance.prefs.locale
            i18n.resolve(saved) ?: i18n.resolveInitial()
        } catch (_: Exception) {
            "en"
        }
        val cat = try {
            FiveMinApp.instance.catalog
        } catch (_: Exception) {
            return
        }
        val title = cat.t(locale, "nudgeNotifTitle")
        val body = cat.t(locale, "nudgeNotifBody")
        val launch = PendingIntent.getActivity(
            appCtx,
            4202,
            Intent(appCtx, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = NotificationCompat.Builder(appCtx, FiveMinApp.CHANNEL_FINISH)
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setColor(Color.parseColor("#2F9A68"))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(launch)
            .setSound(Settings.System.DEFAULT_NOTIFICATION_URI)
        appCtx.getSystemService(NotificationManager::class.java)
            ?.notify(NOTIF_ID, builder.build())
    }

    companion object {
        const val NOTIF_ID = 3002
    }
}
