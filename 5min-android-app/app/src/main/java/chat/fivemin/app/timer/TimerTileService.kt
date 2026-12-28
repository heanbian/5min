package chat.fivemin.app.timer

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import chat.fivemin.app.FiveMinApp
import chat.fivemin.app.MainActivity
import chat.fivemin.app.R

/** Quick Settings tile: start toilet timer, or pause / resume the current session. */
class TimerTileService : TileService() {
    private var listening = false

    override fun onCreate() {
        super.onCreate()
        active = this
    }

    override fun onDestroy() {
        if (active === this) active = null
        listening = false
        super.onDestroy()
    }

    override fun onStartListening() {
        listening = true
        refresh()
    }

    override fun onStopListening() {
        listening = false
    }

    override fun onClick() {
        val run = {
            if (!FiveMinApp.instance.prefs.privacyAccepted) {
                openApp()
            } else {
                TimerController.toggleFromTile(this)
                refresh()
            }
        }
        if (isLocked) {
            unlockAndRun(run)
        } else {
            run()
        }
    }

    private fun refresh() {
        val tile = qsTile ?: return
        val session = TimerSessionStore.read(this)
        tile.label = getString(R.string.tile_label)
        when {
            session.running -> {
                tile.state = Tile.STATE_ACTIVE
                setSubtitle(tile, getString(R.string.tile_running, TimerController.formatRemain(session.remainNow())))
            }
            session.paused -> {
                tile.state = Tile.STATE_ACTIVE
                setSubtitle(tile, getString(R.string.tile_paused, TimerController.formatRemain(session.remainMs)))
            }
            else -> {
                tile.state = Tile.STATE_INACTIVE
                setSubtitle(tile, getString(R.string.tile_idle))
            }
        }
        tile.updateTile()
    }

    private fun setSubtitle(tile: Tile, text: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = text
        }
    }

    private fun openApp() {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        if (Build.VERSION.SDK_INT >= 34) {
            val pi = PendingIntent.getActivity(
                this,
                4301,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            startActivityAndCollapse(pi)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }

    companion object {
        @Volatile
        private var active: TimerTileService? = null
        private val mainHandler = Handler(Looper.getMainLooper())

        /** Push the latest remaining time while Quick Settings is already open. */
        fun requestRefresh() {
            val service = active ?: return
            if (!service.listening) return
            if (Looper.myLooper() == Looper.getMainLooper()) {
                service.refresh()
            } else {
                mainHandler.post {
                    val current = active
                    if (current != null && current.listening) current.refresh()
                }
            }
        }
    }
}
