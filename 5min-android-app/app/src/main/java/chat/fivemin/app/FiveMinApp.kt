package chat.fivemin.app

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import chat.fivemin.app.data.CloudSync
import chat.fivemin.app.data.HistoryStore
import chat.fivemin.app.data.PrefsStore
import chat.fivemin.app.data.KnowledgeCatalog
import chat.fivemin.app.data.LocaleSceneProfiles
import chat.fivemin.app.data.SharedCatalog
import chat.fivemin.app.i18n.I18n
import chat.fivemin.app.notify.NudgeScheduler
import chat.fivemin.app.timer.TimerController

class FiveMinApp : Application() {
    lateinit var prefs: PrefsStore
        private set
    lateinit var history: HistoryStore
        private set
    lateinit var cloudSync: CloudSync
        private set
    lateinit var catalog: SharedCatalog
        private set
    lateinit var i18n: I18n
        private set

    override fun onCreate() {
        super.onCreate()
        instance = this
        prefs = PrefsStore(this)
        history = HistoryStore(this)
        cloudSync = CloudSync(prefs, history)
        catalog = SharedCatalog.load(this)
        LocaleSceneProfiles.load(this)
        KnowledgeCatalog.load(this)
        i18n = I18n(this, catalog)
        ensureChannels()
        // Safety net when BOOT_COMPLETED was missed; BootReceiver also reschedules.
        NudgeScheduler.reschedule(this)
        TimerController.restoreForegroundIfNeeded(this)
        // Cloud pull is owned by TimerViewModel so UI can reload prefs after sync.
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_TIMER,
                getString(R.string.channel_timer),
                NotificationManager.IMPORTANCE_LOW,
            ),
        )
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_FINISH,
                getString(R.string.channel_finish),
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = getString(R.string.channel_finish)
                enableVibration(true)
                enableLights(true)
                setShowBadge(true)
                vibrationPattern = catalog.vibratePatternMs.map { it.toLong() }.toLongArray()
                setSound(
                    android.provider.Settings.System.DEFAULT_NOTIFICATION_URI,
                    android.media.AudioAttributes.Builder()
                        .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION_EVENT)
                        .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
            },
        )
        // Silent channel for muted finish alerts (vibration / banner only).
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_FINISH_SILENT,
                getString(R.string.channel_finish),
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = getString(R.string.channel_finish)
                enableVibration(true)
                setSound(null, null)
            },
        )
    }

    companion object {
        const val CHANNEL_TIMER = "timer_running"
        const val CHANNEL_FINISH = "timer_finish"
        const val CHANNEL_FINISH_SILENT = "timer_finish_silent"
        lateinit var instance: FiveMinApp
            private set
    }
}
