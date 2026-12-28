package chat.fivemin.app.data

import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.max
import kotlin.math.min

/**
 * On-device JSON backup of prefs, custom scenes, and history.
 * Mirrors web `localBackup.js` — never includes cloud device secrets.
 */
object LocalBackup {
    const val KIND = "5min.chat.backup"
    const val VERSION = 1
    const val MAX_BACKUP_BYTES = 1_000_000
    const val MAX_HISTORY_ROWS = 500

    fun buildBackup(prefs: PrefsStore, history: HistoryStore): JSONObject {
        val scenes = JSONArray()
        for (scene in prefs.customScenes()) {
            scenes.put(
                JSONObject()
                    .put("id", scene.id)
                    .put("name", scene.name)
                    .put("min", scene.min),
            )
        }
        val prefPayload = JSONObject()
            .put("locale", prefs.locale)
            .put("ambient", prefs.ambient.ifBlank { "off" })
            .put("storageMode", prefs.storageMode)
            .put("finishTone", prefs.finishTone)
            .put("finishVibrate", prefs.finishVibrate)
            .put("finishNotify", prefs.finishNotify)
            .put("standRitual", prefs.p0.standRitual)
            .put("alertProfile", prefs.p0.alertProfile)
            .put("overtimeInsight", prefs.p0.showOvertimeInsight)
            .put("nudgeEnabled", prefs.retention.nudgeEnabled)
            .put("nudgeHour", prefs.retention.nudgeHour)
            .put("nudgeDays", prefs.retention.nudgeDays)
            .put("customMin", prefs.customMin(5))
            .put("customScenes", scenes)

        val historyArr = JSONArray()
        for (row in history.exportForSync()) {
            historyArr.put(
                JSONObject()
                    .put("id", row.clientId)
                    .put("at", row.at)
                    .put("minutes", row.minutes)
                    .put("sceneId", row.sceneId)
                    .put("elapsedMs", row.elapsedMs),
            )
        }

        val stats = prefs.p0.readOvertimeStats()
        return JSONObject()
            .put("kind", KIND)
            .put("v", VERSION)
            .put("exportedAt", isoNow())
            .put("prefs", prefPayload)
            .put(
                "overtimeStats",
                JSONObject()
                    .put("weekKey", stats.weekKey)
                    .put("count", stats.count)
                    .put("ms", stats.ms),
            )
            .put("history", historyArr)
    }

    fun backupToJson(prefs: PrefsStore, history: HistoryStore): String =
        buildBackup(prefs, history).toString() + "\n"

    fun defaultFileName(nowMs: Long = System.currentTimeMillis()): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return "5min-backup-${fmt.format(Date(nowMs))}.json"
    }

    fun parseBackup(raw: Any?): JSONObject? {
        val obj: JSONObject = when (raw) {
            is JSONObject -> raw
            is String -> {
                var text = raw.removePrefix("\uFEFF").trim()
                if (text.isEmpty() || text.toByteArray(Charsets.UTF_8).size > MAX_BACKUP_BYTES) {
                    return null
                }
                runCatching { JSONObject(text) }.getOrNull() ?: return null
            }
            else -> return null
        }
        if (obj.optString("kind") != KIND) return null
        val v = obj.optInt("v", 0)
        if (v < 1 || v > VERSION) return null
        if (obj.has("deviceSecret") || obj.has("deviceId") || obj.has("recoveryCode")) {
            return null
        }
        val prefs = obj.optJSONObject("prefs")
        if (prefs != null && (prefs.has("deviceSecret") || prefs.has("deviceId"))) {
            return null
        }
        val history = obj.optJSONArray("history")
        if (history != null && history.length() > MAX_HISTORY_ROWS) {
            val rows = mutableListOf<JSONObject>()
            for (i in 0 until history.length()) {
                history.optJSONObject(i)?.let { rows += it }
            }
            rows.sortByDescending { it.optLong("at", 0L) }
            val capped = JSONArray()
            for (row in rows.take(MAX_HISTORY_ROWS)) {
                capped.put(row)
            }
            obj.put("history", capped)
        }
        return obj
    }

    /** Applies backup. Does not change `storageMode` or cloud credentials. */
    fun applyBackup(snapshot: Any?, prefs: PrefsStore, history: HistoryStore): Boolean {
        val parsed = parseBackup(snapshot) ?: return false
        val remote = parsed.optJSONObject("prefs") ?: JSONObject()
        remote.optString("locale").takeIf { it.isNotBlank() }?.let { prefs.locale = AppLocales.normalize(it) }
        remote.optString("ambient").takeIf { it.isNotBlank() }?.let { prefs.ambient = it }
        if (remote.has("finishTone")) prefs.finishTone = remote.optBoolean("finishTone", true)
        if (remote.has("finishVibrate")) prefs.finishVibrate = remote.optBoolean("finishVibrate", true)
        if (remote.has("finishNotify")) prefs.finishNotify = remote.optBoolean("finishNotify", true)
        remote.optString("standRitual").takeIf { it == "off" || it == "basic" }?.let {
            prefs.p0.standRitual = it
        }
        remote.optString("alertProfile").takeIf {
            it == "normal" || it == "quiet" || it == "silent"
        }?.let { prefs.p0.alertProfile = it }
        if (remote.has("overtimeInsight")) {
            prefs.p0.showOvertimeInsight = remote.optBoolean("overtimeInsight", true)
        }
        if (remote.has("nudgeEnabled")) {
            prefs.retention.nudgeEnabled = remote.optBoolean("nudgeEnabled", false)
        }
        if (remote.has("nudgeHour")) {
            prefs.retention.nudgeHour = remote.optInt("nudgeHour", 9)
        }
        remote.optString("nudgeDays").takeIf {
            it == RetentionFeatures.NUDGE_DAYS_EVERYDAY ||
                it == RetentionFeatures.NUDGE_DAYS_WEEKDAYS ||
                it == RetentionFeatures.NUDGE_DAYS_WEEKENDS
        }?.let { prefs.retention.nudgeDays = it }
        if (remote.has("customMin")) prefs.setCustomMin(remote.optInt("customMin", 5))
        val scenesArr = remote.optJSONArray("customScenes")
        if (scenesArr != null) {
            val scenes = mutableListOf<CustomScene>()
            for (i in 0 until scenesArr.length()) {
                val o = scenesArr.optJSONObject(i) ?: continue
                val name = CustomScene.normalizedName(o.optString("name"))
                if (name.isEmpty()) continue
                scenes += CustomScene(
                    id = o.optString("id").ifEmpty { CustomScene.makeId() },
                    name = name,
                    min = CustomScene.clampMinutes(o.optInt("min", 5)),
                )
            }
            prefs.setCustomScenes(scenes)
        }
        parsed.optJSONObject("overtimeStats")?.let { raw ->
            prefs.p0.writeOvertimeStats(
                P0Features.OvertimeStats(
                    weekKey = raw.optString("weekKey").ifBlank { prefs.p0.weekKey() },
                    count = max(0, raw.optInt("count", 0)),
                    ms = max(0L, raw.optLong("ms", 0L)),
                ),
            )
        }
        val hist = parsed.optJSONArray("history")
        if (hist != null) {
            val rows = mutableListOf<HistoryStore.SyncSession>()
            val limit = min(hist.length(), MAX_HISTORY_ROWS)
            for (i in 0 until limit) {
                val o = hist.optJSONObject(i) ?: continue
                var clientId = o.optString("clientId").ifEmpty { o.optString("id") }
                if (clientId.isBlank()) continue
                if (clientId.length > 64) clientId = clientId.take(64)
                val at = o.optLong("at", 0L)
                val minutes = o.optInt("minutes", 0)
                if (at <= 0L || minutes <= 0) continue
                rows += HistoryStore.SyncSession(
                    clientId = clientId,
                    at = at,
                    minutes = minutes,
                    sceneId = o.optString("sceneId"),
                    elapsedMs = o.optLong("elapsedMs", 0L),
                )
            }
            history.replaceAll(rows)
        }
        return true
    }

    private fun isoNow(): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        fmt.timeZone = TimeZone.getTimeZone("UTC")
        return fmt.format(Date())
    }
}
