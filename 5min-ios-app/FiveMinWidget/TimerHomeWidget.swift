import AppIntents
import SwiftUI
import WidgetKit

struct TimerHomeEntry: TimelineEntry {
    let date: Date
    let todayCount: Int
    let streakDays: Int
    let running: Bool
    let endAt: Date?
    let remainMs: Int64

    var sessionActive: Bool {
        running || remainMs > 0
    }
}

struct TimerHomeProvider: TimelineProvider {
    func placeholder(in context: Context) -> TimerHomeEntry {
        TimerHomeEntry(
            date: Date(),
            todayCount: 3,
            streakDays: 7,
            running: true,
            endAt: Date().addingTimeInterval(185),
            remainMs: 185_000
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerHomeEntry) -> Void) {
        completion(makeEntry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TimerHomeEntry>) -> Void) {
        let now = Date()
        let entry = makeEntry(at: now)
        // When counting down, refresh shortly after endAt so the widget drops remain.
        // Otherwise refresh at next local midnight (or 15m) so "today" rolls over.
        let cal = Calendar.current
        let nextMidnight = cal.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 0, second: 5),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(3600)
        let fallback = now.addingTimeInterval(15 * 60)
        var next = min(nextMidnight, fallback)
        if entry.running, let end = entry.endAt, end > now {
            next = min(next, end.addingTimeInterval(1))
        }
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func makeEntry(at date: Date) -> TimerHomeEntry {
        let running = WidgetShared.timerRunning
        let endAt = WidgetShared.timerEndAt
        let remain: Int64
        if running, let end = endAt {
            remain = max(0, Int64(end.timeIntervalSince(date) * 1000))
        } else {
            remain = WidgetShared.timerRemainMs
        }
        return TimerHomeEntry(
            date: date,
            todayCount: WidgetShared.todayCount,
            streakDays: WidgetShared.streakDays,
            running: running && remain > 0,
            endAt: endAt,
            remainMs: remain
        )
    }
}

/// Widget strings from Bundle.main `shared/locales/*.json` (same packs as SharedCatalog).
enum WidgetCopy {
    private static let localeCodes = [
        "zh-CN", "zh-TW", "en", "fr", "ru", "es", "ar", "de", "bo", "ja", "ko", "pt", "id",
    ]
    private static let defaultLocale = "zh-CN"

    static var brand: String { t("brandTitle", fallback: "Toilet Timer") }
    static func todayCount(_ n: Int) -> String {
        t("widgetTodayCount", fallback: "Today · {n}").replacingOccurrences(of: "{n}", with: "\(n)")
    }
    static func streak(_ n: Int) -> String {
        t("widgetStreak", fallback: "{n}-day streak").replacingOccurrences(of: "{n}", with: "\(n)")
    }
    static func remain(_ time: String) -> String {
        t("widgetRemain", fallback: "Left {time}").replacingOccurrences(of: "{time}", with: time)
    }
    static var startToilet: String { t("widgetStartToilet", fallback: "Start toilet") }
    static var startBrush: String { t("widgetStartBrush", fallback: "Start brushing") }
    static var description: String {
        t("widgetDescription", fallback: "Today's sessions · tap to start Toilet Timer")
    }
    static var running: String { t("widgetRunning", fallback: "Countdown") }
    static var paused: String { t("widgetPaused", fallback: "Paused") }
    static var overtime: String { t("widgetOvertime", fallback: "Overtime") }
    static func overtimeElapsed(_ time: String) -> String {
        t("widgetOvertimeElapsed", fallback: "Overtime · +{time}")
            .replacingOccurrences(of: "{time}", with: time)
    }
    static var again: String { t("again", fallback: "Again") }
    static var startWashHands: String { t("widgetStartWashHands", fallback: "Start washing") }
    static var pause: String { t("pause", fallback: "Pause") }
    static var resume: String { t("resume", fallback: "Resume") }
    static var reset: String { t("reset", fallback: "Reset") }
    static var brandSafe: String { t("liveViewBrandSafe", fallback: "Toilet Timer") }
    static var startSafe: String { t("widgetStartSafe", fallback: "Start") }

    private static func t(_ key: String, fallback: String) -> String {
        currentPack()[key] ?? fallback
    }

    private static func currentPack() -> [String: String] {
        loadPack(for: resolveLocale(preferred: Locale.preferredLanguages))
    }

    private static func resolveLocale(preferred: [String]) -> String {
        if let saved = WidgetShared.locale, let hit = match(saved) {
            return hit
        }
        for tag in preferred {
            if let hit = match(tag) { return hit }
        }
        return defaultLocale
    }

    private static func match(_ tag: String) -> String? {
        let lower = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "_", with: "-")
        if lower.isEmpty { return nil }
        if localeCodes.contains(lower) { return lower }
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
        if localeCodes.contains(base) { return base }
        return nil
    }

    private static func loadPack(for code: String) -> [String: String] {
        if let pack = readLocaleJSON(code) { return pack }
        if code != defaultLocale, let pack = readLocaleJSON(defaultLocale) { return pack }
        if let pack = readLocaleJSON("en") { return pack }
        return [:]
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

private enum WidgetBrand {
    static let green = WidgetPalette.brand
    static let greenStrong = WidgetPalette.brandStrong
    static let soft = WidgetPalette.soft
    static let bg = WidgetPalette.bg
    static let ink = WidgetPalette.ink
    static let muted = WidgetPalette.muted
}

struct TimerHomeWidget: Widget {
    let kind = "TimerHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TimerHomeProvider()) { entry in
            TimerHomeWidgetView(entry: entry)
                .widgetURL(WidgetShared.startURL(scene: "toilet"))
        }
        .configurationDisplayName(WidgetCopy.brand)
        .description(WidgetCopy.description)
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct TimerHomeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: TimerHomeEntry

    var body: some View {
        Group {
            if family == .systemLarge {
                largeBody
            } else if family == .systemMedium {
                mediumBody
            } else {
                smallBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, WidgetShared.isRTL ? .rightToLeft : .leftToRight)
        .containerBackground(for: .widget) {
            WidgetBrand.bg
        }
    }

    private var smallBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(WidgetCopy.brandSafe)
                .font(.headline.weight(.semibold))
                .foregroundStyle(WidgetBrand.greenStrong)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            remainBlock
            Text(WidgetCopy.todayCount(entry.todayCount))
                .font(.title3.weight(.semibold))
                .foregroundStyle(WidgetBrand.ink)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if entry.streakDays > 0, !entry.sessionActive {
                Text(WidgetCopy.streak(entry.streakDays))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(WidgetBrand.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if entry.sessionActive {
                pauseResumeButton
            } else {
                Text(WidgetCopy.startSafe)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(WidgetBrand.green)
                    .lineLimit(1)
            }
        }
        .padding(14)
    }

    private var mediumBody: some View {
        HStack(alignment: .center, spacing: 13) {
            VStack(alignment: .leading, spacing: 8) {
                Text(WidgetCopy.brand)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(WidgetBrand.greenStrong)
                    .lineLimit(1)
                remainBlock
                Text(WidgetCopy.todayCount(entry.todayCount))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(WidgetBrand.ink)
                    .monospacedDigit()
                if entry.streakDays > 0 {
                    Text(WidgetCopy.streak(entry.streakDays))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(WidgetBrand.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 8) {
                if entry.sessionActive {
                    pauseResumeButton
                    Button(intent: ResetTimerIntent()) {
                        Text(WidgetCopy.reset)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WidgetBrand.greenStrong)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(WidgetBrand.soft)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    Link(destination: WidgetShared.startURL(scene: "toilet")) {
                        Text(WidgetCopy.startToilet)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(WidgetBrand.green)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    Link(destination: WidgetShared.startURL(scene: "brush")) {
                        Text(WidgetCopy.startBrush)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WidgetBrand.greenStrong)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(WidgetBrand.soft)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    Link(destination: WidgetShared.startURL(scene: "washHands")) {
                        Text(WidgetCopy.startWashHands)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WidgetBrand.greenStrong)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(WidgetBrand.soft)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                }
            }
            .frame(width: 132)
        }
        .padding(16)
    }

    /// StandBy / large Home Screen face: remaining time first, brand-safe copy.
    private var largeBody: some View {
        VStack(spacing: 21) {
            Text(WidgetCopy.brandSafe)
                .font(.title2.weight(.semibold))
                .foregroundStyle(WidgetBrand.greenStrong)
                .lineLimit(1)
            Spacer(minLength: 0)
            largeRemain
            Text(entry.sessionActive ? (entry.running ? WidgetCopy.running : WidgetCopy.paused) : WidgetCopy.startSafe)
                .font(.title3.weight(.medium))
                .foregroundStyle(WidgetBrand.muted)
            Spacer(minLength: 0)
            if entry.sessionActive {
                pauseResumeButton
                    .frame(maxWidth: 220)
            } else {
                Button(intent: StartToiletSurfaceIntent()) {
                    Text(WidgetCopy.startSafe)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: 220)
                        .padding(.vertical, 13)
                        .background(WidgetBrand.green)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(21)
    }

    @ViewBuilder
    private var largeRemain: some View {
        if entry.running, let end = entry.endAt, end > entry.date {
            Text(timerInterval: entry.date...end, countsDown: true)
                .font(.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(WidgetBrand.greenStrong)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        } else if entry.remainMs > 0 {
            Text(formatMs(entry.remainMs))
                .font(.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(WidgetBrand.greenStrong)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        } else {
            Text("5:00")
                .font(.system(.largeTitle, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(WidgetBrand.ink)
        }
    }

    @ViewBuilder
    private var pauseResumeButton: some View {
        if entry.running {
            Button(intent: PauseTimerIntent()) {
                Text(WidgetCopy.pause)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(WidgetBrand.green)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(.plain)
        } else {
            Button(intent: ResumeTimerIntent()) {
                Text(WidgetCopy.resume)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(WidgetBrand.green)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var remainBlock: some View {
        if entry.running, let end = entry.endAt, end > entry.date {
            Text(timerInterval: entry.date...end, countsDown: true)
                .font(.title2.monospacedDigit().weight(.bold))
                .foregroundStyle(WidgetBrand.greenStrong)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        } else if !entry.running, entry.remainMs > 0 {
            Text(WidgetCopy.remain(formatMs(entry.remainMs)))
                .font(.title3.monospacedDigit().weight(.semibold))
                .foregroundStyle(WidgetBrand.greenStrong)
                .lineLimit(1)
        }
    }

    private func formatMs(_ ms: Int64) -> String {
        let totalSec = max(0, ms / 1000)
        let m = totalSec / 60
        let s = totalSec % 60
        return String(format: "%02d:%02d", m, s)
    }
}
