package chat.fivemin.app.timer

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import chat.fivemin.app.R

/**
 * Lock-screen widget (Android 15+ keyguard). Shows remaining time and pause / resume
 * without the scene name.
 */
class TimerLockWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.timer_widget_lock)
            TimerWidgetSupport.bindCompact(context, views, lockScreen = true)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onEnabled(context: Context) {
        requestUpdate(context)
    }

    companion object {
        fun requestUpdate(context: Context) {
            TimerWidgetSupport.requestUpdate(context, TimerLockWidgetProvider::class.java)
        }
    }
}
