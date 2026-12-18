package chat.fivemin.app.data

import android.content.SharedPreferences
import androidx.core.content.edit
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.floor
import kotlin.math.max

/**
 * Retention helpers: streak milestones · daily nudge prefs · week insight.
 * Storage keys match web `retention.js` (`5min.nudge_*` / `5min.milestone_seen`).
 */
class RetentionFeatures(private val sp: SharedPreferences) {

    data class WeekInsight(
        val thisCount: Int,
        val lastCount: Int,
        val thisMins: Int,
        val lastMins: Int,
        val delta: Int,
    )

    data class Snapshot(
        val streak: Int,
        val milestone: Int,
        val next: Int?,
        val recover: Boolean,
        val week: WeekInsight,
        val showNudge: Boolean,
        val tip: DailyTip,
    )

    data class DailyTip(
        val slug: String,
        val titleKey: String,
    )

    var nudgeEnabled: Boolean
        get() = sp.getBoolean(KEY_NUDGE_ENABLED, false)
        set(value) {
            sp.edit { putBoolean(KEY_NUDGE_ENABLED, value) }
        }

    var nudgeHour: Int
        get() {
            val n = if (sp.contains(KEY_NUDGE_HOUR)) sp.getInt(KEY_NUDGE_HOUR, 9) else 9
            return n.coerceIn(0, 23)
        }
        set(value) {
            sp.edit { putInt(KEY_NUDGE_HOUR, value.coerceIn(0, 23)) }
        }

    var nudgeDays: String
        get() {
            val v = sp.getString(KEY_NUDGE_DAYS, NUDGE_DAYS_EVERYDAY) ?: NUDGE_DAYS_EVERYDAY
            return when (v) {
                NUDGE_DAYS_WEEKDAYS, NUDGE_DAYS_WEEKENDS -> v
                else -> NUDGE_DAYS_EVERYDAY
            }
        }
        set(value) {
            val next = when (value) {
                NUDGE_DAYS_WEEKDAYS, NUDGE_DAYS_WEEKENDS -> value
                else -> NUDGE_DAYS_EVERYDAY
            }
            sp.edit { putString(KEY_NUDGE_DAYS, next) }
        }

    var focusQuietEnabled: Boolean
        get() = sp.getBoolean(KEY_QUIET_ENABLED, false)
        set(value) {
            sp.edit { putBoolean(KEY_QUIET_ENABLED, value) }
        }

    var focusQuietStart: Int
        get() = (if (sp.contains(KEY_QUIET_START)) sp.getInt(KEY_QUIET_START, 22) else 22).coerceIn(0, 23)
        set(value) {
            sp.edit { putInt(KEY_QUIET_START, value.coerceIn(0, 23)) }
        }

    var focusQuietEnd: Int
        get() = (if (sp.contains(KEY_QUIET_END)) sp.getInt(KEY_QUIET_END, 7) else 7).coerceIn(0, 23)
        set(value) {
            sp.edit { putInt(KEY_QUIET_END, value.coerceIn(0, 23)) }
        }

    fun isInFocusQuietHours(nowMs: Long = System.currentTimeMillis()): Boolean {
        if (!focusQuietEnabled) return false
        val h = Instant.ofEpochMilli(nowMs).atZone(ZoneId.systemDefault()).hour
        val start = focusQuietStart
        val end = focusQuietEnd
        if (start == end) return false
        return if (start < end) h >= start && h < end else h >= start || h < end
    }

    fun effectiveNudgeHour(hour: Int = nudgeHour): Int {
        val h = hour.coerceIn(0, 23)
        if (!focusQuietEnabled) return h
        val start = focusQuietStart
        val end = focusQuietEnd
        if (start == end) return h
        val inQuiet = if (start < end) h >= start && h < end else h >= start || h < end
        return if (inQuiet) end else h
    }

    /**
     * One-time soft 「结束更可靠」 dialog dismissed (or settings opened).
     * Covers exact-alarm (S+) and/or battery optimization whitelist.
     */
    var batteryOptDismissed: Boolean
        get() = sp.getBoolean(KEY_BATTERY_OPT_DISMISSED, false)
        set(value) {
            sp.edit { putBoolean(KEY_BATTERY_OPT_DISMISSED, value) }
        }

    /** Calendar day key (yyyy-MM-dd) when in-app nudge banner was dismissed. */
    var nudgeBannerDismissedDay: String
        get() = sp.getString(KEY_NUDGE_BANNER_DISMISSED, "").orEmpty()
        set(value) {
            sp.edit { putString(KEY_NUDGE_BANNER_DISMISSED, value) }
        }

    fun dayKey(nowMs: Long = System.currentTimeMillis()): String {
        return Instant.ofEpochMilli(nowMs)
            .atZone(ZoneId.systemDefault())
            .toLocalDate()
            .format(DAY_FMT)
    }

    fun milestoneForStreak(streak: Int): Int {
        val n = max(0, streak)
        var hit = 0
        for (m in MILESTONES) {
            if (n >= m) hit = m
        }
        return hit
    }

    fun nextMilestone(streak: Int): Int? {
        val n = max(0, streak)
        for (m in MILESTONES) {
            if (n < m) return m
        }
        return null
    }

    /**
     * If streak exactly equals a milestone not yet celebrated, return it and mark seen.
     */
    fun consumeNewMilestone(streak: Int): Int? {
        val n = floor(streak.toDouble()).toInt()
        if (n !in MILESTONES) return null
        val seen = readSeenMilestones()
        if (seen.has(n.toString())) return null
        seen.put(n.toString(), System.currentTimeMillis())
        writeSeenMilestones(seen)
        return n
    }

    /** True when yesterday had a session but today does not. */
    fun canRecoverStreakToday(list: List<HistoryItem>): Boolean {
        if (list.isEmpty()) return false
        val zone = ZoneId.systemDefault()
        val days = list.mapTo(HashSet()) { startOfDayMs(it.at, zone) }
        val today = LocalDate.now(zone).atStartOfDay(zone).toInstant().toEpochMilli()
        if (days.contains(today)) return false
        val yday = LocalDate.now(zone).minusDays(1).atStartOfDay(zone).toInstant().toEpochMilli()
        return days.contains(yday)
    }

    /**
     * Compare this Monday-week vs previous Monday-week within history.
     */
    fun weekInsight(list: List<HistoryItem>, weekKeyFn: (Long) -> String): WeekInsight {
        val thisMonday = weekKeyFn(System.currentTimeMillis())
        val thisMondayDate = LocalDate.parse(thisMonday, DAY_FMT)
        val lastMondayDate = thisMondayDate.minusDays(7)
        val lastMonday = lastMondayDate.format(DAY_FMT)
        val thisStart = thisMondayDate.atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val thisEnd = thisMondayDate.plusDays(7).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val lastStart = lastMondayDate.atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val lastEnd = thisStart

        var thisCount = 0
        var lastCount = 0
        var thisMins = 0
        var lastMins = 0
        for (row in list) {
            val at = row.at
            val mins = row.minutes
            when {
                at >= thisStart && at < thisEnd -> {
                    thisCount += 1
                    thisMins += mins
                }
                at >= lastStart && at < lastEnd -> {
                    lastCount += 1
                    lastMins += mins
                }
            }
        }
        return WeekInsight(
            thisCount = thisCount,
            lastCount = lastCount,
            thisMins = thisMins,
            lastMins = lastMins,
            delta = thisCount - lastCount,
        )
    }

    /** Whether [now] falls on a configured nudge day (Sun=0 style via DayOfWeek). */
    fun isNudgeDay(mode: String = nudgeDays, nowMs: Long = System.currentTimeMillis()): Boolean {
        val dow = Instant.ofEpochMilli(nowMs).atZone(ZoneId.systemDefault()).dayOfWeek
        val weekday = dow != DayOfWeek.SATURDAY && dow != DayOfWeek.SUNDAY
        return when (mode) {
            NUDGE_DAYS_WEEKDAYS -> weekday
            NUDGE_DAYS_WEEKENDS -> !weekday
            else -> true
        }
    }

    /**
     * Soft in-app nudge: enabled, correct day, at/after hour, and no session today.
     */
    fun shouldShowInAppNudge(
        todayCount: Int,
        nowMs: Long = System.currentTimeMillis(),
    ): Boolean {
        if (!nudgeEnabled) return false
        if (isInFocusQuietHours(nowMs)) return false
        if (!isNudgeDay(nudgeDays, nowMs)) return false
        val hour = Instant.ofEpochMilli(nowMs).atZone(ZoneId.systemDefault()).hour
        if (hour < effectiveNudgeHour()) return false
        return todayCount <= 0
    }

    fun shouldShowNudgeBanner(todayCount: Int, nowMs: Long = System.currentTimeMillis()): Boolean {
        if (!shouldShowInAppNudge(todayCount, nowMs)) return false
        return nudgeBannerDismissedDay != dayKey(nowMs)
    }

    fun dismissNudgeBannerToday(nowMs: Long = System.currentTimeMillis()) {
        nudgeBannerDismissedDay = dayKey(nowMs)
    }

    /**
     * Next nudge fire time (ms), or null if disabled / no upcoming day within 14 days.
     */
    fun nextNudgeAtMs(fromMs: Long = System.currentTimeMillis()): Long? {
        if (!nudgeEnabled) return null
        val zone = ZoneId.systemDefault()
        val from = Instant.ofEpochMilli(fromMs).atZone(zone)
        val hour = effectiveNudgeHour()
        for (i in 0..14) {
            val day = from.toLocalDate().plusDays(i.toLong())
            val candidate = day.atTime(hour, 0).atZone(zone)
            val ms = candidate.toInstant().toEpochMilli()
            if (ms <= fromMs) continue
            if (!isNudgeDay(nudgeDays, ms)) continue
            if (isInFocusQuietHours(ms)) continue
            return ms
        }
        return null
    }

    fun snapshot(
        list: List<HistoryItem>,
        streak: Int,
        todayCount: Int,
        weekKeyFn: (Long) -> String,
    ): Snapshot {
        return Snapshot(
            streak = streak,
            milestone = milestoneForStreak(streak),
            next = nextMilestone(streak),
            recover = canRecoverStreakToday(list),
            week = weekInsight(list, weekKeyFn),
            showNudge = shouldShowInAppNudge(todayCount),
            tip = dailyTipForToday(),
        )
    }

    private fun readSeenMilestones(): JSONObject {
        val raw = sp.getString(KEY_MILESTONE_SEEN, null) ?: return JSONObject()
        return runCatching { JSONObject(raw) }.getOrDefault(JSONObject())
    }

    private fun writeSeenMilestones(map: JSONObject) {
        sp.edit { putString(KEY_MILESTONE_SEEN, map.toString()) }
    }

    private fun startOfDayMs(at: Long, zone: ZoneId): Long {
        return Instant.ofEpochMilli(at)
            .atZone(zone)
            .toLocalDate()
            .atStartOfDay(zone)
            .toInstant()
            .toEpochMilli()
    }

    companion object {
        val MILESTONES = listOf(3, 7, 14, 30)

        const val NUDGE_DAYS_EVERYDAY = "everyday"
        const val NUDGE_DAYS_WEEKDAYS = "weekdays"
        const val NUDGE_DAYS_WEEKENDS = "weekends"

        /** Mirrors web `retention.js` DAILY_TIPS (includes story tips). */
        val DAILY_TIPS = listOf(
            DailyTip("why-5-minutes", "tipWhy5"),
            DailyTip("phone-and-time", "tipPhoneTime"),
            DailyTip("stand-up-habit", "tipStandUp"),
            DailyTip("start-timer-first", "tipStartFirst"),
            DailyTip("phone-aside", "tipPhoneAside"),
            DailyTip("short-scene-practice", "tipShortScene"),
            DailyTip("handwash-as-end", "tipHandwash"),
            DailyTip("choose-reminder", "tipReminder"),
            DailyTip("watch-the-trend", "tipTrend"),
            DailyTip("scene-beyond-toilet", "tipBeyond"),
            DailyTip("story-ouyang-san-shang", "tipStoryOuyang"),
            DailyTip("story-rome-cloaca", "tipStoryRome"),
            DailyTip("story-harrington-flush", "tipStoryHarrington"),
            DailyTip("story-zen-toilet", "tipStoryZen"),
            DailyTip("story-harappa", "tipStoryHarappa"),
            DailyTip("story-japan-toire", "tipStoryJapan"),
        )

        fun dailyTipForToday(nowMs: Long = System.currentTimeMillis()): DailyTip {
            val zone = ZoneId.systemDefault()
            val d = Instant.ofEpochMilli(nowMs).atZone(zone).toLocalDate()
            // Match JS: day-of-year from Jan 0 → Jan 1 yields 1.
            val day = d.dayOfYear
            val tips = DAILY_TIPS
            if (tips.isEmpty()) return DailyTip("why-5-minutes", "tipWhy5")
            val idx = ((day % tips.size) + tips.size) % tips.size
            return tips[idx]
        }

        private const val KEY_NUDGE_ENABLED = "5min.nudge_enabled"
        private const val KEY_NUDGE_HOUR = "5min.nudge_hour"
        private const val KEY_NUDGE_DAYS = "5min.nudge_days"
        private const val KEY_QUIET_ENABLED = "5min.focus_quiet_enabled"
        private const val KEY_QUIET_START = "5min.focus_quiet_start"
        private const val KEY_QUIET_END = "5min.focus_quiet_end"
        private const val KEY_MILESTONE_SEEN = "5min.milestone_seen"
        private const val KEY_BATTERY_OPT_DISMISSED = "5min.battery_opt_dismissed"
        private const val KEY_NUDGE_BANNER_DISMISSED = "5min.nudge_banner_dismissed_day"

        private val DAY_FMT: DateTimeFormatter =
            DateTimeFormatter.ofPattern("yyyy-MM-dd", Locale.US)
    }
}
