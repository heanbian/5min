import Foundation
import SwiftUI
import UIKit

/// Shared brand palette for App + Widget Extension (hex aligned with `FiveMinColor`).
enum WidgetPalette {
    static let brand = Color(hex: 0x2F9A68)
    static let brandStrong = Color(hex: 0x248556)
    static let soft = Color(light: 0xE5F5EC, dark: 0x1A2E24)
    static let bg = Color(light: 0xEEF6F1, dark: 0x121816)
    static let ink = Color(light: 0x1F2A24, dark: 0xE8EEEA)
    static let muted = Color(light: 0x5F6F66, dark: 0x9AA89F)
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
    static let urlScheme = "fiveMin"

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
               let scene = comps.queryItems?.first(where: { $0.name == "scene" })?.value,
               isPlausibleSceneId(scene) {
                return scene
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
}
