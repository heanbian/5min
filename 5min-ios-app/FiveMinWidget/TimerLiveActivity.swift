import ActivityKit
import SwiftUI
import WidgetKit

struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            lockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.state.sceneTitle)
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.running {
                        Text(timerInterval: Date.now...context.state.endAt, countsDown: true)
                            .monospacedDigit()
                            .frame(width: 64)
                    } else {
                        Text(formatMs(context.state.remainMs))
                            .monospacedDigit()
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.running ? WidgetCopy.running : WidgetCopy.paused)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "timer")
            } compactTrailing: {
                if context.state.running {
                    Text(timerInterval: Date.now...max(Date.now, context.state.endAt), countsDown: true)
                        .monospacedDigit()
                        .frame(maxWidth: 52)
                } else {
                    Text(formatMs(context.state.remainMs))
                        .monospacedDigit()
                }
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<TimerActivityAttributes>) -> some View {
        let brand = WidgetPalette.brand
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(context.attributes.sceneTitle)
                    .font(.headline)
                    .foregroundStyle(WidgetPalette.ink)
                if let count = context.state.todayCount {
                    let streak = context.state.streakDays ?? 0
                    Text(summaryLine(todayCount: count, streakDays: streak))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(brand)
                } else {
                    Text(context.state.running ? WidgetCopy.running : WidgetCopy.paused)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if context.state.todayCount != nil {
                VStack(alignment: .trailing, spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(brand)
                    // Batch 1: one-tap again from the ended Live Activity summary.
                    Link(destination: WidgetShared.startURL(scene: context.attributes.sceneId)) {
                        Text(WidgetCopy.again)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(brand.opacity(0.15))
                            .foregroundStyle(brand)
                            .clipShape(Capsule())
                    }
                }
            } else if context.state.running {
                Text(timerInterval: Date.now...max(Date.now, context.state.endAt), countsDown: true)
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .multilineTextAlignment(.trailing)
            } else {
                Text(formatMs(context.state.remainMs))
                    .font(.title2.monospacedDigit().weight(.semibold))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .environment(\.layoutDirection, WidgetShared.isRTL ? .rightToLeft : .leftToRight)
        .activityBackgroundTint(WidgetPalette.soft)
        .activitySystemActionForegroundColor(WidgetPalette.brandStrong)
    }

    private func summaryLine(todayCount: Int, streakDays: Int) -> String {
        let today = WidgetCopy.todayCount(todayCount)
        if streakDays > 0 {
            return "\(today) · \(WidgetCopy.streak(streakDays))"
        }
        return today
    }

    private func formatMs(_ ms: Int64) -> String {
        let totalSec = max(0, ms / 1000)
        let m = totalSec / 60
        let s = totalSec % 60
        return String(format: "%d:%02d", m, s)
    }
}
