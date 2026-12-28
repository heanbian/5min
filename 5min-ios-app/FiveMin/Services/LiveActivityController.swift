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
    private var overtimeUpdateTask: Task<Void, Never>?
    private var lastOvertimePushAt: Date?
    private var lastOvertimePushedMs: Int64 = -1
    #endif

    /// While foreground: ~1s. Background: 5–15s (lock screen doesn’t need sub-second).
    var overtimeUpdateMinInterval: TimeInterval = 1

    private init() {}

    func setAppActive(_ active: Bool) {
        overtimeUpdateMinInterval = active ? 1 : 10
        if active {
            #if !targetEnvironment(macCatalyst)
            lastOvertimePushAt = nil
            #endif
        }
    }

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
        if activity == nil {
            activity = Activity<TimerActivityAttributes>.activities.first
        }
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

    /// Keep the Live Activity alive through overtime with denser lock-screen copy.
    func enterOvertime(
        sceneTitle: String,
        overtimeMs: Int64,
        todayCount: Int?,
        streakDays: Int?,
        ritualHint: String?
    ) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        guard let activity else { return }
        let prev = activity.content.state
        let state = TimerActivityAttributes.ContentState(
            endAt: prev.endAt,
            remainMs: 0,
            running: false,
            sceneTitle: sceneTitle,
            inOvertime: true,
            overtimeMs: max(0, overtimeMs),
            todayCount: todayCount,
            streakDays: streakDays,
            ritualHint: ritualHint
        )
        lastOvertimePushAt = Date()
        lastOvertimePushedMs = max(0, overtimeMs)
        Task {
            await activity.update(.init(state: state, staleDate: nil))
        }
        #endif
    }

    func updateOvertime(
        overtimeMs: Int64,
        sceneTitle: String,
        todayCount: Int?,
        streakDays: Int?,
        ritualHint: String?,
        force: Bool = false
    ) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        guard let activity else { return }
        let ms = max(0, overtimeMs)
        let now = Date()
        if !force {
            let minInterval = max(1, min(15, overtimeUpdateMinInterval))
            if let last = lastOvertimePushAt, now.timeIntervalSince(last) < minInterval {
                // Foreground: allow when the displayed second changed.
                if minInterval < 5 {
                    if ms == lastOvertimePushedMs { return }
                } else {
                    // Background: throttle hard (5–15s), ignore sub-interval ms churn.
                    return
                }
            }
        }
        lastOvertimePushAt = now
        lastOvertimePushedMs = ms
        let prev = activity.content.state
        let state = TimerActivityAttributes.ContentState(
            endAt: prev.endAt,
            remainMs: 0,
            running: false,
            sceneTitle: sceneTitle,
            inOvertime: true,
            overtimeMs: ms,
            todayCount: todayCount,
            streakDays: streakDays,
            ritualHint: ritualHint
        )
        overtimeUpdateTask?.cancel()
        overtimeUpdateTask = Task {
            await activity.update(.init(state: state, staleDate: nil))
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

    /// Recreate / adopt a Live Activity for restored overtime after process death.
    func ensureOvertime(
        sceneId: String,
        sceneTitle: String,
        overtimeMs: Int64,
        todayCount: Int?,
        streakDays: Int?,
        ritualHint: String?
    ) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if activity == nil, let existing = Activity<TimerActivityAttributes>.activities.first {
            activity = existing
        }
        if activity == nil {
            let attributes = TimerActivityAttributes(
                sceneId: sceneId.isEmpty ? "toilet" : sceneId,
                sceneTitle: sceneTitle
            )
            let state = TimerActivityAttributes.ContentState(
                endAt: Date(),
                remainMs: 0,
                running: false,
                sceneTitle: sceneTitle,
                inOvertime: true,
                overtimeMs: max(0, overtimeMs),
                todayCount: todayCount,
                streakDays: streakDays,
                ritualHint: ritualHint
            )
            do {
                activity = try Activity.request(
                    attributes: attributes,
                    content: .init(state: state, staleDate: nil),
                    pushType: nil
                )
            } catch {
                activity = nil
            }
            return
        }
        enterOvertime(
            sceneTitle: sceneTitle,
            overtimeMs: overtimeMs,
            todayCount: todayCount,
            streakDays: streakDays,
            ritualHint: ritualHint
        )
        #endif
    }

    func end(todayCount: Int? = nil, streakDays: Int? = nil, ritualHint: String? = nil) {
        #if targetEnvironment(macCatalyst)
        return
        #else
        let summaryCount = todayCount
        let summaryStreak = streakDays
        let summaryRitual = ritualHint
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
                        inOvertime: false,
                        overtimeMs: prev.overtimeMs,
                        todayCount: summaryCount,
                        streakDays: summaryStreak,
                        ritualHint: summaryRitual ?? prev.ritualHint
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
