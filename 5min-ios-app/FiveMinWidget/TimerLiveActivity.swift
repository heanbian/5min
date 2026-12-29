import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            lockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(WidgetShared.surfaceSceneTitle(context.state.sceneTitle))
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    trailingClock(context.state)
                        .monospacedDigit()
                        .frame(width: 64)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        Text(statusCaption(context.state))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(context.state.inOvertime ? WidgetPalette.brandStrong : .secondary)
                        if canControl(context.state) {
                            controlButtons(running: context.state.running)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.inOvertime ? "exclamationmark.circle" : "timer")
            } compactTrailing: {
                trailingClock(context.state)
                    .monospacedDigit()
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: context.state.inOvertime ? "exclamationmark.circle" : "timer")
            }
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<TimerActivityAttributes>) -> some View {
        let brand = WidgetPalette.brand
        let state = context.state
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 13) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(WidgetShared.surfaceSceneTitle(context.attributes.sceneTitle))
                        .font(.headline)
                        .foregroundStyle(WidgetPalette.ink)
                    if let count = state.todayCount, !state.inOvertime {
                        let streak = state.streakDays ?? 0
                        Text(summaryLine(todayCount: count, streakDays: streak))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(brand)
                    } else if state.inOvertime {
                        Text(overtimeCaption(state))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WidgetPalette.brandStrong)
                        if let hint = state.ritualHint, !hint.isEmpty {
                            Text(hint)
                                .font(.caption2)
                                .foregroundStyle(WidgetPalette.muted)
                                .lineLimit(2)
                        } else if let count = state.todayCount {
                            Text(summaryLine(todayCount: count, streakDays: state.streakDays ?? 0))
                                .font(.caption2)
                                .foregroundStyle(WidgetPalette.muted)
                        }
                    } else {
                        Text(statusCaption(state))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if state.todayCount != nil, !state.inOvertime {
                    VStack(alignment: .trailing, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(brand)
                        Link(destination: WidgetShared.startURL(scene: context.attributes.sceneId)) {
                            Text(WidgetCopy.again)
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(brand.opacity(0.15))
                                .foregroundStyle(brand)
                                .clipShape(Capsule())
                        }
                    }
                } else if state.inOvertime {
                    Text("+" + formatMs(state.overtimeMs))
                        .font(.title2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(WidgetPalette.brandStrong)
                        .multilineTextAlignment(.trailing)
                } else if state.running {
                    Text(timerInterval: Date.now...max(Date.now, state.endAt), countsDown: true)
                        .font(.title2.monospacedDigit().weight(.semibold))
                        .multilineTextAlignment(.trailing)
                } else {
                    Text(formatMs(state.remainMs))
                        .font(.title2.monospacedDigit().weight(.semibold))
                }
            }
            if canControl(state) {
                controlButtons(running: state.running)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 13)
        .environment(\.layoutDirection, WidgetShared.isRTL ? .rightToLeft : .leftToRight)
        .activityBackgroundTint(state.inOvertime ? WidgetPalette.soft.opacity(0.95) : WidgetPalette.soft)
        .activitySystemActionForegroundColor(WidgetPalette.brandStrong)
    }

    @ViewBuilder
    private func controlButtons(running: Bool) -> some View {
        HStack(spacing: 8) {
            if running {
                Button(intent: PauseTimerIntent()) {
                    Text(WidgetCopy.pause)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .tint(WidgetPalette.brandStrong)
            } else {
                Button(intent: ResumeTimerIntent()) {
                    Text(WidgetCopy.resume)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .tint(WidgetPalette.brandStrong)
            }
            Button(intent: ResetTimerIntent()) {
                Text(WidgetCopy.reset)
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .tint(WidgetPalette.muted)
        }
        .buttonStyle(.bordered)
    }

    private func canControl(_ state: TimerActivityAttributes.ContentState) -> Bool {
        !state.inOvertime && state.todayCount == nil && (state.running || state.remainMs > 0)
    }

    @ViewBuilder
    private func trailingClock(_ state: TimerActivityAttributes.ContentState) -> some View {
        if state.inOvertime {
            Text("+" + formatMs(state.overtimeMs))
        } else if state.running {
            Text(timerInterval: Date.now...max(Date.now, state.endAt), countsDown: true)
        } else {
            Text(formatMs(state.remainMs))
        }
    }

    private func statusCaption(_ state: TimerActivityAttributes.ContentState) -> String {
        if state.inOvertime {
            return WidgetCopy.overtime
        }
        return state.running ? WidgetCopy.running : WidgetCopy.paused
    }

    private func overtimeCaption(_ state: TimerActivityAttributes.ContentState) -> String {
        WidgetCopy.overtimeElapsed(formatMs(state.overtimeMs))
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
