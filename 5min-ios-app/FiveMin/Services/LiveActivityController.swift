import Foundation

#if os(iOS) && !targetEnvironment(macCatalyst)
import ActivityKit
#endif

/// Starts / updates / ends the timer Live Activity (Lock Screen + Dynamic Island).
/// No-ops on Mac Catalyst (ActivityKit APIs require a higher Catalyst OS than our 26 floor).
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()

    #if os(iOS) && !targetEnvironment(macCatalyst)
    private var activity: Activity<TimerActivityAttributes>?
    private var overtimeUpdateTask: Task<Void, Never>?
    private var lastOvertimePushAt: Date?
    private var lastOvertimePushedMs: Int64 = -1
    /// Bumped on every start/end so a late async end cannot dismiss a newly requested activity.
    private var generation = 0
    #endif

    /// While foreground: ~1s. Background: 5–15s (lock screen doesn’t need sub-second).
    var overtimeUpdateMinInterval: TimeInterval = 1

    private init() {}

    func setAppActive(_ active: Bool) {
        overtimeUpdateMinInterval = active ? 1 : 10
        if active {
            #if os(iOS) && !targetEnvironment(macCatalyst)
            lastOvertimePushAt = nil
            #endif
        }
    }

    func start(sceneId: String, sceneTitle: String, endAt: Date, remainMs: Int64) {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        generation += 1
        let token = generation
        Task {
            await endAllImmediate(token: token)
            guard token == generation else { return }
            requestActivity(
                sceneId: sceneId,
                sceneTitle: sceneTitle,
                endAt: endAt,
                remainMs: remainMs,
                running: true
            )
        }
        #endif
    }

    func update(endAt: Date, remainMs: Int64, running: Bool, sceneTitle: String) {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        guard let current = usableActivity() else {
            activity = nil
            return
        }
        activity = current
        let state = TimerActivityAttributes.ContentState(
            endAt: endAt,
            remainMs: remainMs,
            running: running,
            sceneTitle: sceneTitle
        )
        Task {
            await current.update(.init(state: state, staleDate: running ? endAt : nil))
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
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        guard let current = usableActivity() else {
            activity = nil
            return
        }
        activity = current
        let prev = current.content.state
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
            await current.update(.init(state: state, staleDate: nil))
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
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        guard let current = usableActivity() else {
            activity = nil
            return
        }
        activity = current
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
        let prev = current.content.state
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
            await current.update(.init(state: state, staleDate: nil))
        }
        #endif
    }

    /// After process death or a user-dismissed Live Activity, recreate if still counting down.
    func ensureRunning(sceneId: String, sceneTitle: String, endAt: Date, remainMs: Int64) {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        guard remainMs > 0 else { return }
        if let existing = usableActivity() {
            activity = existing
            update(endAt: endAt, remainMs: remainMs, running: true, sceneTitle: sceneTitle)
            return
        }
        activity = nil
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
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if let existing = usableActivity() {
            activity = existing
            enterOvertime(
                sceneTitle: sceneTitle,
                overtimeMs: overtimeMs,
                todayCount: todayCount,
                streakDays: streakDays,
                ritualHint: ritualHint
            )
            return
        }
        activity = nil
        generation += 1
        let token = generation
        Task {
            await endAllImmediate(token: token)
            guard token == generation else { return }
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
        }
        #endif
    }

    func end(todayCount: Int? = nil, streakDays: Int? = nil, ritualHint: String? = nil) {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        generation += 1
        let token = generation
        let summaryCount = todayCount
        let summaryStreak = streakDays
        let summaryRitual = ritualHint
        activity = nil
        Task {
            let targets = Array(Activity<TimerActivityAttributes>.activities)
            for item in targets {
                guard token == generation else { return }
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
        }
        #endif
    }

    #if os(iOS) && !targetEnvironment(macCatalyst)
    private func usableActivity() -> Activity<TimerActivityAttributes>? {
        let items = Activity<TimerActivityAttributes>.activities.filter(Self.isUsable)
        if let activity, items.contains(where: { $0.id == activity.id }) {
            return items.first(where: { $0.id == activity.id })
        }
        return items.first
    }

    private static func isUsable(_ item: Activity<TimerActivityAttributes>) -> Bool {
        switch item.activityState {
        case .active, .stale:
            return true
        default:
            return false
        }
    }

    private func requestActivity(
        sceneId: String,
        sceneTitle: String,
        endAt: Date,
        remainMs: Int64,
        running: Bool
    ) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let attributes = TimerActivityAttributes(
            sceneId: sceneId.isEmpty ? "toilet" : sceneId,
            sceneTitle: sceneTitle
        )
        let state = TimerActivityAttributes.ContentState(
            endAt: endAt,
            remainMs: remainMs,
            running: running,
            sceneTitle: sceneTitle
        )
        do {
            activity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: running ? endAt : nil),
                pushType: nil
            )
        } catch {
            activity = nil
        }
    }

    /// End leftover activities and wait until they disappear, unless a newer start/end superseded this call.
    private func endAllImmediate(token: Int) async {
        let targets = Array(Activity<TimerActivityAttributes>.activities)
        for item in targets {
            guard token == generation else { return }
            await item.end(nil, dismissalPolicy: .immediate)
        }
        activity = nil
    }
    #endif
}
