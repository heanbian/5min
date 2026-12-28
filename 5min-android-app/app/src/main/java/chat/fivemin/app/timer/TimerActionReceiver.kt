package chat.fivemin.app.timer

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import chat.fivemin.app.MainActivity

/** Notification / widget actions. Not exported; other apps cannot pause or reset the timer. */
class TimerActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            ACTION_PAUSE -> TimerController.pause(context)
            ACTION_RESUME -> TimerController.resume(context)
            ACTION_RESET -> TimerController.reset(context)
            ACTION_TOGGLE -> TimerController.toggleFromTile(context)
            ACTION_START_TOILET -> {
                if (!TimerController.startScene(context, TimerController.DEFAULT_SCENE_ID)) {
                    openApp(context)
                }
            }
        }
    }

    companion object {
        const val ACTION_PAUSE = "chat.fivemin.app.action.TIMER_PAUSE"
        const val ACTION_RESUME = "chat.fivemin.app.action.TIMER_RESUME"
        const val ACTION_RESET = "chat.fivemin.app.action.TIMER_RESET"
        const val ACTION_TOGGLE = "chat.fivemin.app.action.TIMER_TOGGLE"
        const val ACTION_START_TOILET = "chat.fivemin.app.action.TIMER_START_TOILET"

        fun pending(context: Context, action: String, requestCode: Int): PendingIntent {
            val intent = Intent(context, TimerActionReceiver::class.java).setAction(action)
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun openApp(context: Context) {
            val launch = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            context.startActivity(launch)
        }
    }
}
