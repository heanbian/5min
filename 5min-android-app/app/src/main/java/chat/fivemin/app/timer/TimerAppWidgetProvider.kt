package chat.fivemin.app.timer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.MainActivity
import chat.fivemin.app.R
import chat.fivemin.app.ShortcutActivity
import chat.fivemin.app.data.HistoryStore
import java.util.Locale
import kotlin.math.max

/**
 * Home-screen widget: today count + streak + optional remain while running,
 * with quick-start toilet / brush / washHands via non-exported [ShortcutActivity].
 */
class TimerAppWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onEnabled(context: Context) {
        requestUpdate(context)
    }

    companion object {
        fun requestUpdate(context: Context) {
            val appContext = context.applicationContext
            val mgr = AppWidgetManager.getInstance(appContext)
            val ids = mgr.getAppWidgetIds(
                ComponentName(appContext, TimerAppWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            val intent = Intent(appContext, TimerAppWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            appContext.sendBroadcast(intent)
        }

        private fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val count = todaySessionCount(context)
            val streak = streakDays(context)
            val remainMs = runningRemainMs()
            val views = RemoteViews(context.packageName, R.layout.timer_widget).apply {
                setTextViewText(
                    R.id.widget_today_count,
                    context.getString(R.string.widget_today_count, count),
                )
                if (streak > 0) {
                    setViewVisibility(R.id.widget_streak, View.VISIBLE)
                    setTextViewText(
                        R.id.widget_streak,
                        context.getString(R.string.widget_streak, streak),
                    )
                } else {
                    setViewVisibility(R.id.widget_streak, View.GONE)
                }
                if (remainMs != null && remainMs > 0L) {
                    setViewVisibility(R.id.widget_remain, View.VISIBLE)
                    setTextViewText(R.id.widget_remain, formatRemain(remainMs))
                } else {
                    setViewVisibility(R.id.widget_remain, View.GONE)
                }
                setOnClickPendingIntent(R.id.widget_root, openAppPending(context))
                setOnClickPendingIntent(
                    R.id.widget_start_toilet,
                    startScenePending(context, "toilet", REQUEST_TOILET),
                )
                setOnClickPendingIntent(
                    R.id.widget_start_brush,
                    startScenePending(context, "brush", REQUEST_BRUSH),
                )
                setOnClickPendingIntent(
                    R.id.widget_start_wash_hands,
                    startScenePending(context, "washHands", REQUEST_WASH_HANDS),
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun todaySessionCount(context: Context): Int {
            return try {
                FiveMinApp.instance.history.todayStats().first
            } catch (_: Exception) {
                try {
                    HistoryStore(context.applicationContext).todayStats().first
                } catch (_: Exception) {
                    0
                }
            }
        }

        private fun streakDays(context: Context): Int {
            return try {
                FiveMinApp.instance.history.streakDays()
            } catch (_: Exception) {
                try {
                    HistoryStore(context.applicationContext).streakDays()
                } catch (_: Exception) {
                    0
                }
            }
        }

        private fun runningRemainMs(): Long? {
            val endAt = TimerForegroundService.currentEndAt()
            if (endAt <= 0L) return null
            val remain = max(0L, endAt - System.currentTimeMillis())
            return remain.takeIf { it > 0L }
        }

        private fun formatRemain(ms: Long): String {
            val totalSec = ((ms + 999L) / 1000L).coerceAtLeast(0L)
            val m = totalSec / 60L
            val s = totalSec % 60L
            return String.format(Locale.US, "%02d:%02d", m, s)
        }

        private fun openAppPending(context: Context): PendingIntent {
            val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            return PendingIntent.getActivity(
                context,
                REQUEST_OPEN,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun startScenePending(context: Context, sceneId: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, ShortcutActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                putExtra(ShortcutActivity.EXTRA_SCENE_ID, sceneId)
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private const val REQUEST_OPEN = 4101
        private const val REQUEST_TOILET = 4102
        private const val REQUEST_BRUSH = 4103
        private const val REQUEST_WASH_HANDS = 4104
    }
}
