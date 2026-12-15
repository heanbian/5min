import Foundation

#if !targetEnvironment(macCatalyst)
import ActivityKit
#endif

/// Starts / updates / ends the timer Live Activity (Lock Screen + Dynamic Island).
/// No-ops on Mac Catalyst (ActivityKit APIs require a higher Catalyst OS than our 26 floor).
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()

    #if !targetEnvironment(macCatalyst)
    private var activity: Activity<TimerActivityAttributes>?
    #endif

    private init() {}

    func start(sceneId: String, sceneTitle: String, endAt: Date, remainMs: Int64) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        end()
        let attributes = TimerActivityAttributes(
            sceneId: sceneId.isEmpty ? "toilet" : sceneId,
            sceneTitle: sceneTitle
        )
        let state = TimerActivityAttributes.ContentState(
            endAt: endAt,
            remainMs: remainMs,
            running: true,
            sceneTitle: sceneTitle
        )
        do {
            activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: endAt),
                pushType: nil
            )
        } catch {
            activity = nil
        }
        #endif
    }

    func update(endAt: Date, remainMs: Int64, running: Bool, sceneTitle: String) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        guard let activity else { return }
        let state = TimerActivityAttributes.ContentState(
            endAt: endAt,
            remainMs: remainMs,
            running: running,
            sceneTitle: sceneTitle
        )
        Task {
            await activity.update(.init(state: state, staleDate: running ? endAt : nil))
        }
        #endif
    }

    /// After process death the in-memory activity is gone; recreate if still counting down.
    func ensureRunning(sceneId: String, sceneTitle: String, endAt: Date, remainMs: Int64) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        guard remainMs > 0 else { return }
        if activity != nil {
            update(endAt: endAt, remainMs: remainMs, running: true, sceneTitle: sceneTitle)
            return
        }
        if let existing = Activity<TimerActivityAttributes>.activities.first {
            activity = existing
            update(endAt: endAt, remainMs: remainMs, running: true, sceneTitle: sceneTitle)
            return
        }
        start(sceneId: sceneId, sceneTitle: sceneTitle, endAt: endAt, remainMs: remainMs)
        #endif
    }

    func end(todayCount: Int? = nil, streakDays: Int? = nil) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        let summaryCount = todayCount
        let summaryStreak = streakDays
        let current = activity
        activity = nil
        Task {
            let targets: [Activity<TimerActivityAttributes>]
            if let current {
                targets = [current]
            } else {
                targets = Array(Activity<TimerActivityAttributes>.activities)
            }
            for item in targets {
                if let summaryCount {
                    let prev = item.content.state
                    let state = TimerActivityAttributes.ContentState(
                        endAt: prev.endAt,
                        remainMs: 0,
                        running: false,
                        sceneTitle: prev.sceneTitle,
                        todayCount: summaryCount,
                        streakDays: summaryStreak
                    )
                    await item.end(
                        .init(state: state, staleDate: nil),
                        dismissalPolicy: .after(.now.addingTimeInterval(8))
                    )
                } else {
                    await item.end(nil, dismissalPolicy: .immediate)
                }
            }
            for item in Activity<TimerActivityAttributes>.activities where item.id != current?.id {
                await item.end(nil, dismissalPolicy: .immediate)
            }
        }
        #endif
    }
}
