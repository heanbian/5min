package chat.fivemin.app.timer

import android.content.ComponentName
import android.content.Context
import android.service.quicksettings.TileService

/** Refresh widgets and the Quick Settings tile after timer state changes. */
object TimerSurfaces {
    fun requestUpdate(context: Context) {
        val app = context.applicationContext
        TimerAppWidgetProvider.requestUpdate(app)
        TimerCompactWidgetProvider.requestUpdate(app)
        TimerLockWidgetProvider.requestUpdate(app)
        TimerTileService.requestRefresh()
        runCatching {
            TileService.requestListeningState(
                app,
                ComponentName(app, TimerTileService::class.java),
            )
        }
    }
}
