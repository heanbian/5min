import AppIntents
import SwiftUI
import WidgetKit

struct TimerLockWidget: Widget {
    let kind = "TimerLockWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TimerHomeProvider()) { entry in
            TimerLockWidgetView(entry: entry)
        }
        .configurationDisplayName(WidgetCopy.brandSafe)
        .description(WidgetCopy.description)
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct TimerLockWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var entry: TimerHomeEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                circularBody
            case .accessoryInline:
                inlineBody
            default:
                rectangularBody
            }
        }
        .environment(\.layoutDirection, WidgetShared.isRTL ? .rightToLeft : .leftToRight)
        .containerBackground(for: .widget) {
            AccessoryWidgetBackground()
        }
    }

    private var circularBody: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 2) {
                Image(systemName: "timer")
                    .font(.caption2)
                if entry.running, let end = entry.endAt, end > entry.date {
                    Text(timerInterval: entry.date...end, countsDown: true)
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                } else if entry.remainMs > 0 {
                    Text(formatMs(entry.remainMs))
                        .font(.caption2.monospacedDigit().weight(.semibold))
                } else {
                    Text(WidgetCopy.startSafe)
                        .font(.caption2.weight(.semibold))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
            }
        }
        .widgetURL(entry.sessionActive ? nil : WidgetShared.startURL(scene: "toilet"))
    }

    private var rectangularBody: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                Text(WidgetCopy.brandSafe)
                    .font(.headline)
                    .lineLimit(1)
                if entry.running, let end = entry.endAt, end > entry.date {
                    Text(timerInterval: entry.date...end, countsDown: true)
                        .font(.body.monospacedDigit().weight(.semibold))
                } else if entry.remainMs > 0 {
                    Text("\(WidgetCopy.paused) · \(formatMs(entry.remainMs))")
                        .font(.caption.monospacedDigit())
                } else {
                    Text(WidgetCopy.startSafe)
                        .font(.caption)
                }
            }
            Spacer(minLength: 0)
            if entry.sessionActive {
                if entry.running {
                    Button(intent: PauseTimerIntent()) {
                        Image(systemName: "pause.fill")
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: ResumeTimerIntent()) {
                        Image(systemName: "play.fill")
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button(intent: StartToiletSurfaceIntent()) {
                    Image(systemName: "play.fill")
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var inlineBody: some View {
        if entry.running, let end = entry.endAt, end > entry.date {
            Text("\(WidgetCopy.brandSafe) \(Text(timerInterval: entry.date...end, countsDown: true))")
        } else if entry.remainMs > 0 {
            Text("\(WidgetCopy.brandSafe) \(formatMs(entry.remainMs))")
        } else {
            Text("\(WidgetCopy.brandSafe) \(WidgetCopy.startSafe)")
        }
    }

    private func formatMs(_ ms: Int64) -> String {
        let totalSec = max(0, ms / 1000)
        let m = totalSec / 60
        let s = totalSec % 60
        return String(format: "%d:%02d", m, s)
    }
}
