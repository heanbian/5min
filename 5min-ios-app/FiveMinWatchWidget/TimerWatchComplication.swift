import SwiftUI
import WidgetKit

struct TimerWatchEntry: TimelineEntry {
    let date: Date
    let running: Bool
    let remainMs: Int64
    let endAt: Date?
    let brandSafe: String
}

struct TimerWatchProvider: TimelineProvider {
    func placeholder(in context: Context) -> TimerWatchEntry {
        TimerWatchEntry(date: Date(), running: false, remainMs: 5 * 60 * 1000, endAt: nil, brandSafe: "Toilet Timer")
    }

    func getSnapshot(in context: Context, completion: @escaping (TimerWatchEntry) -> Void) {
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TimerWatchEntry>) -> Void) {
        let entry = current()
        let next = Date().addingTimeInterval(entry.running ? 15 : 60)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func current() -> TimerWatchEntry {
        let snap = WatchTimerStore.load()
        return TimerWatchEntry(
            date: Date(),
            running: snap.running,
            remainMs: snap.remainMs,
            endAt: snap.endAt,
            brandSafe: snap.brandSafe
        )
    }
}

struct TimerWatchComplication: Widget {
    let kind = "TimerWatchComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TimerWatchProvider()) { entry in
            TimerWatchComplicationView(entry: entry)
        }
        .configurationDisplayName(Text(WatchComplicationCopy.brand))
        .description(Text(WatchComplicationCopy.remainHint))
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCorner,
        ])
    }
}

struct TimerWatchComplicationView: View {
    @Environment(\.widgetFamily) private var family
    var entry: TimerWatchEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(entry.brandSafe) \(remainText)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.brandSafe)
                    .font(.headline)
                Text(remainText)
                    .font(.title3.monospacedDigit().weight(.semibold))
            }
        default:
            VStack(spacing: 2) {
                Image(systemName: "timer")
                    .font(.caption2)
                Text(remainText)
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
        }
    }

    private var remainText: String {
        if entry.running, let end = entry.endAt, end > entry.date {
            let ms = Int64(end.timeIntervalSince(entry.date) * 1000)
            return format(ms)
        }
        if entry.remainMs > 0 {
            return format(entry.remainMs)
        }
        return "05:00"
    }

    private func format(_ ms: Int64) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

private enum WatchComplicationCopy {
    static var brand: String {
        let snap = WatchTimerStore.load()
        return snap.brandSafe.isEmpty ? "Toilet Timer" : snap.brandSafe
    }

    static var remainHint: String {
        let code = Locale.preferredLanguages.first?.lowercased() ?? "en"
        if code.hasPrefix("zh-hant") || code.contains("zh-tw") { return "剩餘時間" }
        if code.hasPrefix("zh") { return "剩余时间" }
        return "Remaining time"
    }
}
