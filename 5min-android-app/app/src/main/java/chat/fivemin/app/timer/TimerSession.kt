package chat.fivemin.app.timer

import android.content.Context
import androidx.core.content.edit
import kotlin.math.max

data class TimerSession(
    val running: Boolean = false,
    val paused: Boolean = false,
    val endAt: Long = 0L,
    val remainMs: Long = 0L,
    val totalMs: Long = 0L,
    val sceneId: String = "",
) {
    val active: Boolean get() = running || paused

    fun remainNow(nowMs: Long = System.currentTimeMillis()): Long = when {
        running -> max(0L, endAt - nowMs)
        paused -> max(0L, remainMs)
        else -> 0L
    }
}

/** Durable countdown snapshot shared by the UI, notification, tile, and widgets. */
object TimerSessionStore {
    private const val PREFS = "5min_timer_session"
    private const val KEY_RUNNING = "running"
    private const val KEY_PAUSED = "paused"
    private const val KEY_END_AT = "end_at"
    private const val KEY_REMAIN = "remain_ms"
    private const val KEY_TOTAL = "total_ms"
    private const val KEY_SCENE = "scene_id"

    fun read(context: Context): TimerSession {
        val sp = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return TimerSession(
            running = sp.getBoolean(KEY_RUNNING, false),
            paused = sp.getBoolean(KEY_PAUSED, false),
            endAt = sp.getLong(KEY_END_AT, 0L),
            remainMs = sp.getLong(KEY_REMAIN, 0L),
            totalMs = sp.getLong(KEY_TOTAL, 0L),
            sceneId = sp.getString(KEY_SCENE, "").orEmpty(),
        )
    }

    fun saveRunning(
        context: Context,
        endAt: Long,
        remainMs: Long,
        totalMs: Long,
        sceneId: String,
    ) {
        write(
            context,
            TimerSession(
                running = true,
                paused = false,
                endAt = endAt,
                remainMs = remainMs,
                totalMs = totalMs,
                sceneId = sceneId,
            ),
        )
    }

    fun savePaused(
        context: Context,
        remainMs: Long,
        totalMs: Long,
        sceneId: String,
    ) {
        write(
            context,
            TimerSession(
                running = false,
                paused = true,
                endAt = 0L,
                remainMs = remainMs,
                totalMs = totalMs,
                sceneId = sceneId,
            ),
        )
    }

    fun clear(context: Context) {
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit { clear() }
    }

    private fun write(context: Context, session: TimerSession) {
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit {
            putBoolean(KEY_RUNNING, session.running)
            putBoolean(KEY_PAUSED, session.paused)
            putLong(KEY_END_AT, session.endAt)
            putLong(KEY_REMAIN, session.remainMs)
            putLong(KEY_TOTAL, session.totalMs)
            putString(KEY_SCENE, session.sceneId)
        }
    }
}
