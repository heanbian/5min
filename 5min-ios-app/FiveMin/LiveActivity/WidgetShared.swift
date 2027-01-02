import Foundation
import SwiftUI
import UIKit

/// Shared brand palette for App + Widget Extension (hex aligned with `FiveMinColor`).
enum WidgetPalette {
    static let brand = Color(hex: 0x2F9A68)
    static let brandStrong = Color(hex: 0x248556)
    static let soft = Color(light: 0xE5F5EC, dark: 0x1A2E24)
    static let bg = Color(light: 0xEEF6F1, dark: 0x121816)
    static let ink = Color(light: 0x1C2822, dark: 0xE8EEEA)
    static let text = Color(light: 0x2A3831, dark: 0xDCE4DF)
    static let muted = Color(light: 0x55645C, dark: 0x9AA89F)
}

private extension Color {
    init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    init(light: UInt32, dark: UInt32) {
        self.init(
            uiColor: UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                let r = CGFloat((hex >> 16) & 0xFF) / 255
                let g = CGFloat((hex >> 8) & 0xFF) / 255
                let b = CGFloat(hex & 0xFF) / 255
                return UIColor(red: r, green: g, blue: b, alpha: 1)
            }
        )
    }
}

/// App Group bridge for Home Widget today-count / streak / timer remain + optional pending scene.
enum WidgetShared {
    static let appGroupId = "group.chat.5min.app"
    static let todayCountKey = "widget.todayCount"
    static let streakDaysKey = "widget.streakDays"
    static let pendingSceneKey = "widget.pendingSceneId"
    static let pendingStartKey = "widget.pendingStart"
    static let localeKey = "widget.locale"
    static let timerRunningKey = "widget.timerRunning"
    static let timerEndAtKey = "widget.timerEndAt"
    static let timerRemainMsKey = "widget.timerRemainMs"
    static let sessionKnownKey = "widget.sessionKnown"
    static let sessionActiveKey = "widget.sessionActive"
    static let sessionTotalMsKey = "widget.sessionTotalMs"
    static let sessionSceneIdKey = "widget.sessionSceneId"
    static let sessionSceneTitleKey = "widget.sessionSceneTitle"
    static let sessionUpdatedAtKey = "widget.sessionUpdatedAt"
    static let sessionPausedKey = "widget.sessionPaused"
    static let privacyAcceptedKey = "widget.privacyAccepted"
    static let showSceneNamesKey = "widget.showSceneNames"
    static let finishNotifyKey = "widget.finishNotify"
    static let finishToneKey = "widget.finishTone"
    static let finishAlarmKitKey = "widget.finishAlarmKit"
    static let finishAlarmIdKey = "widget.finishAlarmId"
    static let lastSceneIdKey = "widget.lastSceneId"
    static let focusVibrateOnlyKey = "widget.focusVibrateOnly"
    static let urlScheme = "fiveMin"
    static let surfaceDidChange = Notification.Name("chat.5min.app.timerSurface")
    static let surfaceDarwinName = "chat.5min.app.timerSurface" as CFString

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }

    static func setTodayCount(_ count: Int) {
        defaults.set(count, forKey: todayCountKey)
    }

    static var todayCount: Int {
        defaults.integer(forKey: todayCountKey)
    }

    static func setStreakDays(_ days: Int) {
        defaults.set(max(0, days), forKey: streakDaysKey)
    }

    static var streakDays: Int {
        defaults.integer(forKey: streakDaysKey)
    }

    static func setRetentionStats(todayCount: Int, streakDays: Int) {
        setTodayCount(todayCount)
        setStreakDays(streakDays)
    }

    /// Publish countdown state for the home widget (mirrors Live Activity App Group usage).
    static func setTimerState(running: Bool, endAt: Date?, remainMs: Int64) {
        defaults.set(running, forKey: timerRunningKey)
        defaults.set(max(0, remainMs), forKey: timerRemainMsKey)
        if let endAt {
            defaults.set(endAt.timeIntervalSince1970, forKey: timerEndAtKey)
        } else {
            defaults.removeObject(forKey: timerEndAtKey)
        }
    }

    static func clearTimerState() {
        defaults.set(false, forKey: timerRunningKey)
        defaults.removeObject(forKey: timerEndAtKey)
        defaults.set(0, forKey: timerRemainMsKey)
    }

    static var timerRunning: Bool {
        defaults.bool(forKey: timerRunningKey)
    }

    static var timerEndAt: Date? {
        let raw = defaults.double(forKey: timerEndAtKey)
        guard raw > 0 else { return nil }
        return Date(timeIntervalSince1970: raw)
    }

    static var timerRemainMs: Int64 {
        let n = defaults.object(forKey: timerRemainMsKey) as? NSNumber
        return max(0, n?.int64Value ?? Int64(defaults.integer(forKey: timerRemainMsKey)))
    }

    /// Live remain while running (from endAt), else stored remain when paused mid-session.
    static var displayRemainMs: Int64? {
        if timerRunning, let end = timerEndAt {
            let ms = Int64(end.timeIntervalSinceNow * 1000)
            return ms > 0 ? ms : nil
        }
        let remain = timerRemainMs
        return remain > 0 ? remain : nil
    }

    static func setLocale(_ code: String?) {
        let trimmed = (code ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            defaults.removeObject(forKey: localeKey)
        } else {
            defaults.set(trimmed, forKey: localeKey)
        }
    }

    static var locale: String? {
        let value = defaults.string(forKey: localeKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }

    /// App Group locale first, else system preferred language — for Widget / Live Activity RTL.
    static var isRTL: Bool {
        let tag = (locale ?? Locale.preferredLanguages.first ?? "").lowercased()
        return tag.hasPrefix("ar") || tag.contains("-ar") || tag.hasPrefix("he") || tag.hasPrefix("fa")
    }

    static func setPendingScene(_ id: String?, autoStart: Bool = true) {
        if let id, !id.isEmpty {
            defaults.set(id, forKey: pendingSceneKey)
            defaults.set(autoStart, forKey: pendingStartKey)
        } else {
            defaults.removeObject(forKey: pendingSceneKey)
            defaults.removeObject(forKey: pendingStartKey)
        }
    }

    static func takePendingScene() -> (scene: String, autoStart: Bool)? {
        let id = defaults.string(forKey: pendingSceneKey)
        let autoStart = defaults.object(forKey: pendingStartKey) as? Bool ?? true
        defaults.removeObject(forKey: pendingSceneKey)
        defaults.removeObject(forKey: pendingStartKey)
        guard let id, !id.isEmpty else { return nil }
        return (id, autoStart)
    }

    static func startURL(scene: String = "toilet", autoStart: Bool = true) -> URL {
        var comps = URLComponents()
        comps.scheme = urlScheme
        comps.host = "start"
        var items = [URLQueryItem(name: "scene", value: scene)]
        if autoStart {
            items.append(URLQueryItem(name: "start", value: "1"))
        }
        comps.queryItems = items
        return comps.url ?? URL(string: "\(urlScheme)://start?scene=\(scene)&start=1")!
    }

    static func sceneId(from url: URL) -> String? {
        guard let scheme = url.scheme, scheme.caseInsensitiveCompare(urlScheme) == .orderedSame else {
            return nil
        }
        let host = (url.host ?? "").lowercased()
        if host == "start" || url.path.contains("start") {
            if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let scene = comps.queryItems?.first(where: { $0.name == "scene" })?.value {
                let trimmed = scene.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty { return "toilet" }
                // Reject path-like / junk query values instead of falling back to toilet.
                return isPlausibleSceneId(trimmed) ? trimmed : nil
            }
            return "toilet"
        }
        return nil
    }

    /// `start=1` / `start=true` / host `start` without explicit start=0 → auto-start.
    static func shouldAutoStart(from url: URL) -> Bool {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return true
        }
        guard let raw = comps.queryItems?.first(where: { $0.name == "start" })?.value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        else {
            return true
        }
        return raw == "1" || raw == "true" || raw == "yes"
    }

    /// Catalog ids (`toilet`) or custom ids (`custom_<uuid>`); reject arbitrary query junk.
    static func isPlausibleSceneId(_ raw: String) -> Bool {
        let id = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id.count <= 64 else { return false }
        if id.hasPrefix("custom_") {
            let rest = String(id.dropFirst("custom_".count))
            return rest.range(of: #"^[0-9a-fA-F-]{36}$"#, options: .regularExpression) != nil
        }
        return id.range(of: #"^[a-z][a-z0-9_]{0,47}$"#, options: .regularExpression) != nil
    }

    struct SessionSnapshot {
        var active: Bool
        var running: Bool
        var paused: Bool
        var endAt: Date?
        var remainMs: Int64
        var totalMs: Int64
        var sceneId: String?
        var sceneTitle: String
        var updatedAt: TimeInterval
    }

    static var sessionKnown: Bool {
        defaults.bool(forKey: sessionKnownKey)
    }

    static var sessionActive: Bool {
        defaults.bool(forKey: sessionActiveKey)
    }

    static var sessionUpdatedAt: TimeInterval {
        defaults.double(forKey: sessionUpdatedAtKey)
    }

    static var sessionTotalMs: Int64 {
        let n = defaults.object(forKey: sessionTotalMsKey) as? NSNumber
        return max(0, n?.int64Value ?? Int64(defaults.integer(forKey: sessionTotalMsKey)))
    }

    static var sessionSceneId: String? {
        let value = defaults.string(forKey: sessionSceneIdKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }

    static var sessionSceneTitle: String {
        defaults.string(forKey: sessionSceneTitleKey) ?? ""
    }

    static func loadSession() -> SessionSnapshot {
        SessionSnapshot(
            active: sessionActive,
            running: timerRunning,
            paused: defaults.bool(forKey: sessionPausedKey),
            endAt: timerEndAt,
            remainMs: timerRemainMs,
            totalMs: sessionTotalMs,
            sceneId: sessionSceneId,
            sceneTitle: sessionSceneTitle,
            updatedAt: sessionUpdatedAt
        )
    }

    static func saveSession(
        running: Bool,
        endAt: Date?,
        remainMs: Int64,
        totalMs: Int64,
        sceneId: String?,
        sceneTitle: String,
        updatedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        let remain = max(0, remainMs)
        let paused = !running && remain > 0 && totalMs > 0
        let active = (running && remain > 0) || paused
        defaults.set(true, forKey: sessionKnownKey)
        defaults.set(active, forKey: sessionActiveKey)
        defaults.set(paused, forKey: sessionPausedKey)
        defaults.set(max(0, totalMs), forKey: sessionTotalMsKey)
        defaults.set(updatedAt, forKey: sessionUpdatedAtKey)
        if let sceneId, !sceneId.isEmpty {
            defaults.set(sceneId, forKey: sessionSceneIdKey)
            lastSceneId = sceneId
        } else {
            defaults.removeObject(forKey: sessionSceneIdKey)
        }
        defaults.set(sceneTitle, forKey: sessionSceneTitleKey)
        if active {
            setTimerState(running: running && remain > 0, endAt: running ? endAt : nil, remainMs: remain)
        } else {
            clearTimerState()
        }
    }

    static func clearSession(updatedAt: TimeInterval = Date().timeIntervalSince1970) {
        defaults.set(true, forKey: sessionKnownKey)
        defaults.set(false, forKey: sessionActiveKey)
        defaults.set(false, forKey: sessionPausedKey)
        defaults.set(updatedAt, forKey: sessionUpdatedAtKey)
        defaults.removeObject(forKey: sessionTotalMsKey)
        defaults.removeObject(forKey: sessionSceneIdKey)
        defaults.removeObject(forKey: sessionSceneTitleKey)
        clearTimerState()
    }

    static var privacyAccepted: Bool {
        get { defaults.bool(forKey: privacyAcceptedKey) }
        set { defaults.set(newValue, forKey: privacyAcceptedKey) }
    }

    /// Lock screen / widgets / Live Activity hide scene names unless the user opts in.
    static var showSceneNames: Bool {
        get { defaults.bool(forKey: showSceneNamesKey) }
        set { defaults.set(newValue, forKey: showSceneNamesKey) }
    }

    static var finishNotify: Bool {
        get {
            if defaults.object(forKey: finishNotifyKey) == nil { return true }
            return defaults.bool(forKey: finishNotifyKey)
        }
        set { defaults.set(newValue, forKey: finishNotifyKey) }
    }

    static var finishTone: Bool {
        get {
            if defaults.object(forKey: finishToneKey) == nil { return true }
            return defaults.bool(forKey: finishToneKey)
        }
        set { defaults.set(newValue, forKey: finishToneKey) }
    }

    /// Optional AlarmKit finish alert. Default off.
    static var finishAlarmKit: Bool {
        get { defaults.bool(forKey: finishAlarmKitKey) }
        set { defaults.set(newValue, forKey: finishAlarmKitKey) }
    }

    static var finishAlarmId: String? {
        get {
            let value = defaults.string(forKey: finishAlarmIdKey)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return value.isEmpty ? nil : value
        }
        set {
            if let newValue, !newValue.isEmpty {
                defaults.set(newValue, forKey: finishAlarmIdKey)
            } else {
                defaults.removeObject(forKey: finishAlarmIdKey)
            }
        }
    }

    static var lastSceneId: String? {
        get {
            let value = defaults.string(forKey: lastSceneIdKey)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return value.isEmpty ? nil : value
        }
        set {
            if let newValue, !newValue.isEmpty {
                defaults.set(newValue, forKey: lastSceneIdKey)
            } else {
                defaults.removeObject(forKey: lastSceneIdKey)
            }
        }
    }

    /// Focus filter: Sleep / Do Not Disturb finish as vibrate-only.
    static var focusVibrateOnly: Bool {
        get { defaults.bool(forKey: focusVibrateOnlyKey) }
        set { defaults.set(newValue, forKey: focusVibrateOnlyKey) }
    }

    static func surfaceSceneTitle(_ sceneTitle: String) -> String {
        let trimmed = sceneTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if showSceneNames, !trimmed.isEmpty { return trimmed }
        return localeText("liveViewBrandSafe", fallback: "Toilet Timer")
    }

    static func localeText(_ key: String, fallback: String) -> String {
        currentLocalePack()[key] ?? fallback
    }

    static func postSurfaceDidChange() {
        NotificationCenter.default.post(name: surfaceDidChange, object: nil)
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(surfaceDarwinName),
            nil,
            nil,
            true
        )
    }

    private static func currentLocalePack() -> [String: String] {
        let code = resolvedLocaleCode()
        if let pack = readLocaleJSON(code) { return pack }
        if code != "zh-CN", let pack = readLocaleJSON("zh-CN") { return pack }
        if let pack = readLocaleJSON("en") { return pack }
        return [:]
    }

    private static func resolvedLocaleCode() -> String {
        if let saved = locale, let hit = matchLocale(saved) { return hit }
        for tag in Locale.preferredLanguages {
            if let hit = matchLocale(tag) { return hit }
        }
        return "zh-CN"
    }

    private static func matchLocale(_ tag: String) -> String? {
        let lower = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "_", with: "-")
        if lower.isEmpty { return nil }
        let codes = ["zh-CN", "zh-TW", "en", "fr", "ru", "es", "ar", "de", "bo", "ja", "ko", "pt", "id"]
        if codes.contains(lower) { return lower }
        let parts = lower.split(separator: "-").map(String.init)
        let base = parts.first?.lowercased() ?? ""
        let region = parts.count > 1 ? parts[1].uppercased() : ""
        if base == "zh" {
            if ["TW", "HK", "MO"].contains(region) || lower.lowercased().contains("hant") {
                return "zh-TW"
            }
            return "zh-CN"
        }
        if base == "en" { return "en" }
        if codes.contains(base) { return base }
        return nil
    }

    private static func readLocaleJSON(_ code: String) -> [String: String]? {
        let url = Bundle.main.url(forResource: code, withExtension: "json", subdirectory: "shared/locales")
            ?? Bundle.main.url(forResource: code, withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        var flat: [String: String] = [:]
        for (k, v) in obj {
            flat[k] = "\(v)"
        }
        return flat
    }
}
