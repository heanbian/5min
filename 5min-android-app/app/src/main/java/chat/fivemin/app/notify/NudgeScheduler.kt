package chat.fivemin.app.notify

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.MainActivity

/**
 * Schedules the next daily revisit nudge via [AlarmManager].
 * Prefer [AlarmManager.setAlarmClock] when exact alarms are allowed; otherwise inexact.
 * Also call [reschedule] from app start (and [BootReceiver] after reboot).
 */
object NudgeScheduler {
    const val ACTION_NUDGE = "chat.fivemin.app.action.DAILY_NUDGE"
    private const val TAG = "NudgeScheduler"
    private const val REQUEST_CODE = 4201
    private const val REQUEST_SHOW = 4203

    fun reschedule(context: Context) {
        val appCtx = context.applicationContext
        cancel(appCtx)
        val retention = try {
            FiveMinApp.instance.prefs.retention
        } catch (_: Exception) {
            return
        }
        if (!retention.nudgeEnabled) return
        val at = retention.nextNudgeAtMs() ?: return
        scheduleAt(appCtx, at)
    }

    fun cancel(context: Context) {
        val am = context.getSystemService(AlarmManager::class.java) ?: return
        try {
            am.cancel(pending(context))
        } catch (_: Exception) {
            // ignore
        }
    }

    private fun scheduleAt(context: Context, atMs: Long) {
        val am = context.getSystemService(AlarmManager::class.java) ?: return
        val pi = pending(context)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pi)
                return
            }
            // setAlarmClock surfaces in the status bar and is more reliable for habit reminders.
            val show = PendingIntent.getActivity(
                context,
                REQUEST_SHOW,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            am.setAlarmClock(AlarmManager.AlarmClockInfo(atMs, show), pi)
        } catch (e: SecurityException) {
            Log.w(TAG, "exact/alarm-clock denied, fallback", e)
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pi)
            } catch (e2: Exception) {
                Log.e(TAG, "nudge schedule failed", e2)
            }
        } catch (e: Exception) {
            Log.e(TAG, "nudge schedule failed", e)
        }
    }

    private fun pending(context: Context): PendingIntent {
        val intent = Intent(context, NudgeReceiver::class.java).apply {
            action = ACTION_NUDGE
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
