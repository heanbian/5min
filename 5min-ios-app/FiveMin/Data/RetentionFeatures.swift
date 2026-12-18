import Foundation

/// Retention helpers: streak milestones · daily nudge prefs · week insight.
/// Mirrors `5min-web/public/js/retention.js`.
enum RetentionFeatures {
    /// Includes 30 — backed by persisted streak (not limited to 14-day history window).
    static let milestones = [3, 7, 14, 30]

    static let nudgeDaysEveryday = "everyday"
    static let nudgeDaysWeekdays = "weekdays"
    static let nudgeDaysWeekends = "weekends"

    private static let nudgeEnabledKey = "5min.nudge_enabled"
    private static let nudgeHourKey = "5min.nudge_hour"
    private static let nudgeDaysKey = "5min.nudge_days"
    private static let quietEnabledKey = "5min.focus_quiet_enabled"
    private static let quietStartKey = "5min.focus_quiet_start"
    private static let quietEndKey = "5min.focus_quiet_end"
    private static let milestoneSeenKey = "5min.milestone_seen"
    private static let nudgeBannerDismissKey = "5min.nudge_banner_dismiss"

    private static var defaults: UserDefaults { .standard }

    // MARK: - Nudge prefs

    static func getNudgeEnabled() -> Bool {
        defaults.bool(forKey: nudgeEnabledKey)
    }

    static func setNudgeEnabled(_ on: Bool) {
        defaults.set(on, forKey: nudgeEnabledKey)
    }

    static func getNudgeHour() -> Int {
        guard let raw = defaults.object(forKey: nudgeHourKey) else { return 9 }
        let n: Int
        if let v = raw as? Int {
            n = v
        } else if let v = raw as? NSNumber {
            n = v.intValue
        } else {
            return 9
        }
        return max(0, min(23, n))
    }

    @discardableResult
    static func setNudgeHour(_ hour: Int) -> Int {
        let n = max(0, min(23, hour))
        defaults.set(n, forKey: nudgeHourKey)
        return n
    }

    static func getNudgeDays() -> String {
        let v = defaults.string(forKey: nudgeDaysKey) ?? nudgeDaysEveryday
        if v == nudgeDaysWeekdays || v == nudgeDaysWeekends { return v }
        return nudgeDaysEveryday
    }

    @discardableResult
    static func setNudgeDays(_ mode: String) -> String {
        let next: String
        if mode == nudgeDaysWeekdays || mode == nudgeDaysWeekends {
            next = mode
        } else {
            next = nudgeDaysEveryday
        }
        defaults.set(next, forKey: nudgeDaysKey)
        return next
    }

    // MARK: - Quiet hours (skip daily nudge only)

    static func getFocusQuietEnabled() -> Bool {
        defaults.bool(forKey: quietEnabledKey)
    }

    static func setFocusQuietEnabled(_ on: Bool) {
        defaults.set(on, forKey: quietEnabledKey)
    }

    static func getFocusQuietStart() -> Int {
        guard let raw = defaults.object(forKey: quietStartKey) else { return 22 }
        let n = (raw as? NSNumber)?.intValue ?? (raw as? Int) ?? 22
        return max(0, min(23, n))
    }

    @discardableResult
    static func setFocusQuietStart(_ hour: Int) -> Int {
        let n = max(0, min(23, hour))
        defaults.set(n, forKey: quietStartKey)
        return n
    }

    static func getFocusQuietEnd() -> Int {
        guard let raw = defaults.object(forKey: quietEndKey) else { return 7 }
        let n = (raw as? NSNumber)?.intValue ?? (raw as? Int) ?? 7
        return max(0, min(23, n))
    }

    @discardableResult
    static func setFocusQuietEnd(_ hour: Int) -> Int {
        let n = max(0, min(23, hour))
        defaults.set(n, forKey: quietEndKey)
        return n
    }

    static func isInFocusQuietHours(now: Date = Date()) -> Bool {
        guard getFocusQuietEnabled() else { return false }
        let h = Calendar.current.component(.hour, from: now)
        let start = getFocusQuietStart()
        let end = getFocusQuietEnd()
        if start == end { return false }
        if start < end { return h >= start && h < end }
        return h >= start || h < end
    }

    /// Nudge fire hour shifted past quiet window when needed.
    static func effectiveNudgeHour(_ hour: Int? = nil) -> Int {
        let h = hour ?? getNudgeHour()
        guard getFocusQuietEnabled() else { return h }
        let start = getFocusQuietStart()
        let end = getFocusQuietEnd()
        if start == end { return h }
        let inQuiet = start < end ? (h >= start && h < end) : (h >= start || h < end)
        return inQuiet ? end : h
    }

    // MARK: - Milestones

    /// Highest milestone reached by streak, or 0.
    static func milestoneForStreak(_ streak: Int) -> Int {
        let n = max(0, streak)
        var hit = 0
        for m in milestones where n >= m {
            hit = m
        }
        return hit
    }

    /// Next milestone above streak, or nil if past 30.
    static func nextMilestone(_ streak: Int) -> Int? {
        let n = max(0, streak)
        for m in milestones where n < m {
            return m
        }
        return nil
    }

    private static func readSeenMilestones() -> [String: Double] {
        guard let raw = defaults.string(forKey: milestoneSeenKey),
              let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        var out: [String: Double] = [:]
        for (k, v) in obj {
            if let n = v as? Double {
                out[k] = n
            } else if let n = v as? Int {
                out[k] = Double(n)
            } else if let n = v as? NSNumber {
                out[k] = n.doubleValue
            }
        }
        return out
    }

    private static func writeSeenMilestones(_ map: [String: Double]) {
        guard let data = try? JSONSerialization.data(withJSONObject: map),
              let raw = String(data: data, encoding: .utf8) else { return }
        defaults.set(raw, forKey: milestoneSeenKey)
    }

    /// If streak exactly equals a milestone not yet celebrated, return it and mark seen.
    @discardableResult
    static func consumeNewMilestone(_ streak: Int) -> Int? {
        let n = streak
        guard milestones.contains(n) else { return nil }
        var seen = readSeenMilestones()
        let key = String(n)
        if seen[key] != nil { return nil }
        seen[key] = Date().timeIntervalSince1970 * 1000
        writeSeenMilestones(seen)
        return n
    }

    // MARK: - Streak recover / week insight

    /// True when yesterday had a session but today does not (streak can still continue).
    static func canRecoverStreakToday(_ list: [HistoryItem]? = nil) -> Bool {
        let rows = list ?? HistoryStore.shared.getHistory()
        if rows.isEmpty { return false }
        let days = Set(rows.map { dayKey(ms: $0.at) })
        let todayKey = dayKey(date: Date())
        if days.contains(todayKey) { return false }
        guard let yday = Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: Date())) else {
            return false
        }
        return days.contains(dayKey(date: yday))
    }

    struct WeekInsight: Equatable {
        var thisCount: Int
        var lastCount: Int
        var thisMins: Int
        var lastMins: Int
        var delta: Int
    }

    /// Compare this Monday-week vs previous Monday-week within history.
    static func weekInsight(_ list: [HistoryItem]? = nil) -> WeekInsight {
        let rows = list ?? HistoryStore.shared.getHistory()
        let thisMonday = P0Features.weekKey()
        guard let thisStart = parseLocalDay(thisMonday) else {
            return WeekInsight(thisCount: 0, lastCount: 0, thisMins: 0, lastMins: 0, delta: 0)
        }
        let lastMondayDate = Calendar.current.date(byAdding: .day, value: -7, to: thisStart) ?? thisStart
        let lastMonday = P0Features.weekKey(now: lastMondayDate)
        let thisEnd = Calendar.current.date(byAdding: .day, value: 7, to: thisStart) ?? thisStart
        let lastEnd = thisStart
        guard let lastStart = parseLocalDay(lastMonday) else {
            return WeekInsight(thisCount: 0, lastCount: 0, thisMins: 0, lastMins: 0, delta: 0)
        }

        let thisStartMs = Int64(thisStart.timeIntervalSince1970 * 1000)
        let thisEndMs = Int64(thisEnd.timeIntervalSince1970 * 1000)
        let lastStartMs = Int64(lastStart.timeIntervalSince1970 * 1000)
        let lastEndMs = Int64(lastEnd.timeIntervalSince1970 * 1000)

        var thisCount = 0
        var lastCount = 0
        var thisMins = 0
        var lastMins = 0
        for row in rows {
            let at = row.at
            let mins = row.minutes
            if at >= thisStartMs && at < thisEndMs {
                thisCount += 1
                thisMins += mins
            } else if at >= lastStartMs && at < lastEndMs {
                lastCount += 1
                lastMins += mins
            }
        }
        return WeekInsight(
            thisCount: thisCount,
            lastCount: lastCount,
            thisMins: thisMins,
            lastMins: lastMins,
            delta: thisCount - lastCount
        )
    }

    // MARK: - Daily tip (mirrors web retention.js DAILY_TIPS)

    struct DailyTip: Equatable {
        let slug: String
        let titleKey: String
    }

    /// Knowledge tips for homepage rotation (includes story tips when catalog has stories).
    static let dailyTips: [DailyTip] = [
        DailyTip(slug: "why-5-minutes", titleKey: "tipWhy5"),
        DailyTip(slug: "phone-and-time", titleKey: "tipPhoneTime"),
        DailyTip(slug: "stand-up-habit", titleKey: "tipStandUp"),
        DailyTip(slug: "start-timer-first", titleKey: "tipStartFirst"),
        DailyTip(slug: "phone-aside", titleKey: "tipPhoneAside"),
        DailyTip(slug: "short-scene-practice", titleKey: "tipShortScene"),
        DailyTip(slug: "handwash-as-end", titleKey: "tipHandwash"),
        DailyTip(slug: "choose-reminder", titleKey: "tipReminder"),
        DailyTip(slug: "watch-the-trend", titleKey: "tipTrend"),
        DailyTip(slug: "scene-beyond-toilet", titleKey: "tipBeyond"),
        DailyTip(slug: "story-ouyang-san-shang", titleKey: "tipStoryOuyang"),
        DailyTip(slug: "story-rome-cloaca", titleKey: "tipStoryRome"),
        DailyTip(slug: "story-harrington-flush", titleKey: "tipStoryHarrington"),
        DailyTip(slug: "story-zen-toilet", titleKey: "tipStoryZen"),
        DailyTip(slug: "story-harappa", titleKey: "tipStoryHarappa"),
        DailyTip(slug: "story-japan-toire", titleKey: "tipStoryJapan"),
    ]

    static func dailyTipForToday(now: Date = Date()) -> DailyTip {
        let cal = Calendar.current
        // Match JS day-of-year rotation (Jan 1 → 1).
        let day = cal.ordinality(of: .day, in: .year, for: now) ?? 1
        let tips = dailyTips
        let idx = tips.isEmpty ? 0 : ((day % tips.count) + tips.count) % tips.count
        return tips[idx]
    }

    // MARK: - In-app nudge

    /// Whether today is a nudge day given mode (Calendar weekday: 1=Sun).
    static func isNudgeDay(mode: String? = nil, now: Date = Date()) -> Bool {
        let m = mode ?? getNudgeDays()
        let dow = Calendar.current.component(.weekday, from: now) // 1=Sun … 7=Sat
        let weekday = dow >= 2 && dow <= 6
        if m == nudgeDaysWeekdays { return weekday }
        if m == nudgeDaysWeekends { return !weekday }
        return true
    }

    /// Soft in-app nudge: enabled, correct day, at/after hour, and no session today.
    static func shouldShowInAppNudge(now: Date = Date(), todayCount: Int? = nil) -> Bool {
        if !getNudgeEnabled() { return false }
        if isInFocusQuietHours(now: now) { return false }
        if !isNudgeDay(mode: getNudgeDays(), now: now) { return false }
        if Calendar.current.component(.hour, from: now) < effectiveNudgeHour() { return false }
        let count = todayCount ?? HistoryStore.shared.todayStats().count
        return count <= 0
    }

    static func dayKeyNow(now: Date = Date()) -> String {
        dayKey(date: now)
    }

    static func getNudgeBannerDismissedDay() -> String {
        defaults.string(forKey: nudgeBannerDismissKey) ?? ""
    }

    static func dismissInAppNudgeForToday(now: Date = Date()) {
        defaults.set(dayKey(date: now), forKey: nudgeBannerDismissKey)
    }

    static func shouldShowInAppNudgeBanner(now: Date = Date(), todayCount: Int? = nil) -> Bool {
        shouldShowInAppNudge(now: now, todayCount: todayCount)
            && getNudgeBannerDismissedDay() != dayKey(date: now)
    }

    // MARK: - Cloud prefs

    static func retentionPrefsPayload() -> [String: Any] {
        [
            "nudgeEnabled": getNudgeEnabled(),
            "nudgeHour": getNudgeHour(),
            "nudgeDays": getNudgeDays(),
            "focusQuietEnabled": getFocusQuietEnabled(),
            "focusQuietStart": getFocusQuietStart(),
            "focusQuietEnd": getFocusQuietEnd(),
        ]
    }

    static func applyRetentionPrefs(_ remote: [String: Any]?) {
        guard let remote else { return }
        if let enabled = remote["nudgeEnabled"] as? Bool {
            setNudgeEnabled(enabled)
        } else if let enabled = remote["nudgeEnabled"] as? NSNumber {
            setNudgeEnabled(enabled.boolValue)
        }
        if let hour = remote["nudgeHour"] as? Int {
            setNudgeHour(hour)
        } else if let hour = remote["nudgeHour"] as? NSNumber {
            setNudgeHour(hour.intValue)
        }
        if let days = remote["nudgeDays"] as? String {
            setNudgeDays(days)
        }
        if let q = remote["focusQuietEnabled"] as? Bool {
            setFocusQuietEnabled(q)
        } else if let q = remote["focusQuietEnabled"] as? NSNumber {
            setFocusQuietEnabled(q.boolValue)
        }
        if let h = remote["focusQuietStart"] as? Int {
            setFocusQuietStart(h)
        } else if let h = remote["focusQuietStart"] as? NSNumber {
            setFocusQuietStart(h.intValue)
        }
        if let h = remote["focusQuietEnd"] as? Int {
            setFocusQuietEnd(h)
        } else if let h = remote["focusQuietEnd"] as? NSNumber {
            setFocusQuietEnd(h.intValue)
        }
    }

    /// Calendar weekdays (1=Sun … 7=Sat) matching nudge days mode.
    static func matchingCalendarWeekdays(_ mode: String? = nil) -> [Int] {
        let m = mode ?? getNudgeDays()
        if m == nudgeDaysWeekdays { return [2, 3, 4, 5, 6] }
        if m == nudgeDaysWeekends { return [1, 7] }
        return [1, 2, 3, 4, 5, 6, 7]
    }

    // MARK: - Helpers

    private static func dayKey(ms: Int64) -> String {
        dayKey(date: Date(timeIntervalSince1970: TimeInterval(ms) / 1000.0))
    }

    private static func dayKey(date: Date) -> String {
        let cal = Calendar.current
        let y = cal.component(.year, from: date)
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func parseLocalDay(_ key: String) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else { return nil }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        return Calendar.current.date(from: comps)
    }
}
