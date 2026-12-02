package chat.fivemin.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import chat.fivemin.app.notify.NudgeScheduler

/**
 * Re-arms the daily nudge alarm after reboot / app update.
 * [NudgeScheduler.reschedule] is also called on app start as a safety net.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (
            action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != Intent.ACTION_LOCKED_BOOT_COMPLETED
        ) {
            return
        }
        NudgeScheduler.reschedule(context.applicationContext)
    }
}
