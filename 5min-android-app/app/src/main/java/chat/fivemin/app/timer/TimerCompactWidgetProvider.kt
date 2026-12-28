package chat.fivemin.app.timer

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import chat.fivemin.app.R

/** 2×2 home widget: start toilet timer, or pause / resume the current session. */
class TimerCompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.timer_widget_compact)
            TimerWidgetSupport.bindCompact(context, views, lockScreen = false)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onEnabled(context: Context) {
        requestUpdate(context)
    }

    companion object {
        fun requestUpdate(context: Context) {
            TimerWidgetSupport.requestUpdate(context, TimerCompactWidgetProvider::class.java)
        }
    }
}
