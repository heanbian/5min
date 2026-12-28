package chat.fivemin.app.timer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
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

/** Shared widget rendering for home, compact, and lock-screen providers. */
internal object TimerWidgetSupport {
    fun requestUpdate(context: Context, provider: Class<*>) {
        val app = context.applicationContext
        val mgr = AppWidgetManager.getInstance(app)
        val ids = mgr.getAppWidgetIds(ComponentName(app, provider))
        if (ids.isEmpty()) return
        val intent = Intent(app, provider).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        app.sendBroadcast(intent)
    }

    fun bindHome(context: Context, views: RemoteViews) {
        val session = TimerSessionStore.read(context)
        val count = todaySessionCount(context)
        val streak = streakDays(context)
        views.setTextViewText(
            R.id.widget_today_count,
            context.getString(R.string.widget_today_count, count),
        )
        if (streak > 0) {
            views.setViewVisibility(R.id.widget_streak, View.VISIBLE)
            views.setTextViewText(R.id.widget_streak, context.getString(R.string.widget_streak, streak))
        } else {
            views.setViewVisibility(R.id.widget_streak, View.GONE)
        }
        bindRemain(context, views, session)
        views.setOnClickPendingIntent(R.id.widget_root, openAppPending(context, 4101))
        if (session.active) {
            views.setViewVisibility(R.id.widget_idle_actions, View.GONE)
            views.setViewVisibility(R.id.widget_active_actions, View.VISIBLE)
            bindActiveActions(context, views, session, 4110)
        } else {
            views.setViewVisibility(R.id.widget_idle_actions, View.VISIBLE)
            views.setViewVisibility(R.id.widget_active_actions, View.GONE)
            views.setOnClickPendingIntent(
                R.id.widget_start_toilet,
                startScenePending(context, "toilet", 4102),
            )
            views.setOnClickPendingIntent(
                R.id.widget_start_brush,
                startScenePending(context, "brush", 4103),
            )
            views.setOnClickPendingIntent(
                R.id.widget_start_wash_hands,
                startScenePending(context, "washHands", 4104),
            )
        }
    }

    fun bindCompact(context: Context, views: RemoteViews, lockScreen: Boolean) {
        val session = TimerSessionStore.read(context)
        views.setOnClickPendingIntent(R.id.widget_root, openAppPending(context, if (lockScreen) 4201 else 4151))
        if (session.active) {
            views.setViewVisibility(R.id.widget_compact_idle, View.GONE)
            views.setViewVisibility(R.id.widget_compact_active, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_compact_status,
                context.getString(if (session.paused) R.string.notif_paused else R.string.notif_running),
            )
            views.setTextViewText(
                R.id.widget_compact_remain,
                TimerController.formatRemain(session.remainNow()),
            )
            bindActiveActions(context, views, session, if (lockScreen) 4210 else 4160)
        } else {
            views.setViewVisibility(R.id.widget_compact_idle, View.VISIBLE)
            views.setViewVisibility(R.id.widget_compact_active, View.GONE)
            views.setTextViewText(
                R.id.widget_compact_start,
                context.getString(if (lockScreen) R.string.widget_start_timer else R.string.widget_start_toilet),
            )
            views.setOnClickPendingIntent(
                R.id.widget_compact_start,
                TimerActionReceiver.pending(
                    context,
                    TimerActionReceiver.ACTION_START_TOILET,
                    if (lockScreen) 4202 else 4152,
                ),
            )
        }
    }

    private fun bindRemain(context: Context, views: RemoteViews, session: TimerSession) {
        val remain = session.remainNow()
        if (session.active && remain > 0L) {
            views.setViewVisibility(R.id.widget_remain, View.VISIBLE)
            val label = if (session.paused) {
                "${context.getString(R.string.notif_paused)} · ${TimerController.formatRemain(remain)}"
            } else {
                TimerController.formatRemain(remain)
            }
            views.setTextViewText(R.id.widget_remain, label)
        } else {
            views.setViewVisibility(R.id.widget_remain, View.GONE)
        }
    }

    private fun bindActiveActions(
        context: Context,
        views: RemoteViews,
        session: TimerSession,
        requestBase: Int,
    ) {
        if (session.running) {
            val pause = context.getString(R.string.action_pause)
            views.setTextViewText(R.id.widget_primary_action, pause)
            views.setContentDescription(R.id.widget_primary_action, pause)
            views.setOnClickPendingIntent(
                R.id.widget_primary_action,
                TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_PAUSE, requestBase),
            )
        } else {
            val resume = context.getString(R.string.action_resume)
            views.setTextViewText(R.id.widget_primary_action, resume)
            views.setContentDescription(R.id.widget_primary_action, resume)
            views.setOnClickPendingIntent(
                R.id.widget_primary_action,
                TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_RESUME, requestBase + 1),
            )
        }
        views.setOnClickPendingIntent(
            R.id.widget_reset_action,
            TimerActionReceiver.pending(context, TimerActionReceiver.ACTION_RESET, requestBase + 2),
        )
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

    private fun openAppPending(context: Context, requestCode: Int): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            requestCode,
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
}
