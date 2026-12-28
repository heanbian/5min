package chat.fivemin.app.timer

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import chat.fivemin.app.R

/**
 * Home-screen widget: today count + streak + remain while running,
 * with quick-start or pause / resume / reset.
 */
class TimerAppWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.timer_widget)
            TimerWidgetSupport.bindHome(context, views)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onEnabled(context: Context) {
        requestUpdate(context)
    }

    companion object {
        fun requestUpdate(context: Context) {
            TimerWidgetSupport.requestUpdate(context, TimerAppWidgetProvider::class.java)
        }
    }
}
