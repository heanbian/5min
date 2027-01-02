import Foundation
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

#if os(iOS) && !targetEnvironment(macCatalyst)
import ActivityKit
#endif

/// Pause / resume / reset / start that can run from Live Activity, widgets, and Control Center.
enum TimerSurfaceController {
    static let finishId = "chat.5min.app.timer.finish"
    private static let appBundleId = "chat.5min.app"

    static var isRunning: Bool {
        let snap = currentSnapshot()
        return snap.running && snap.remainMs > 0
    }

    static var isPaused: Bool {
        let snap = currentSnapshot()
        return (snap.paused || snap.active) && !snap.running && snap.remainMs > 0
    }

    static var isActive: Bool {
        isRunning || isPaused
    }

    /// Idle → start toilet 5 min. Running → pause. Paused → resume.
    @discardableResult
    static func toggle() async -> Bool {
        if isRunning {
            await pause()
            return true
        }
        if isPaused {
            await resume()
            return true
        }
        return await startScene("toilet")
    }

    @discardableResult
    static func startScene(_ sceneId: String) async -> Bool {
        guard WidgetShared.privacyAccepted else { return false }
        guard WidgetShared.isPlausibleSceneId(sceneId) else { return false }
        let id = sceneId
        let minutes = sceneMinutes(id)
        let totalMs = Int64(minutes) * 60_000
        let remainMs = totalMs
        let endAt = Date().addingTimeInterval(Double(remainMs) / 1000.0)
        let title = sceneTitle(for: id)
        WidgetShared.saveSession(
            running: true,
            endAt: endAt,
            remainMs: remainMs,
            totalMs: totalMs,
            sceneId: id,
            sceneTitle: title
        )
        persistAppSessionIfNeeded(
            running: true,
            endAt: endAt,
            totalMs: totalMs,
            remainMs: remainMs,
            sceneId: id
        )
        scheduleFinishIfNeeded(endAt: endAt, sceneId: id, minutes: minutes, sceneTitle: title)
        if isAppProcess {
            FinishAlarmService.syncWithCurrentSession()
        }
        await upsertLiveActivity(
            sceneId: id,
            sceneTitle: title,
            endAt: endAt,
            remainMs: remainMs,
            running: true
        )
        reloadSurfaces()
        return true
    }

    static func pause(remainMs hint: Int64? = nil) async {
        adoptPausedAppSessionIfNeeded()
        var snap = currentSnapshot()
        if !snap.running {
            if let hint, hint > 0, !snap.active {
                seedPausedSession(remainMs: hint, from: snap)
                reloadSurfaces()
            }
            return
        }
        snap = currentSnapshot()
        guard snap.running, snap.remainMs > 0 else { return }
        let remain = snap.remainMs
        WidgetShared.saveSession(
            running: false,
            endAt: nil,
            remainMs: remain,
            totalMs: max(snap.totalMs, remain),
            sceneId: snap.sceneId,
            sceneTitle: snap.sceneTitle
        )
        persistAppSessionIfNeeded(
            running: false,
            endAt: nil,
            totalMs: max(snap.totalMs, remain),
            remainMs: remain,
            sceneId: snap.sceneId
        )
        cancelFinish()
        await updateLiveActivity(
            endAt: Date().addingTimeInterval(Double(remain) / 1000.0),
            remainMs: remain,
            running: false,
            sceneTitle: snap.sceneTitle
        )
        reloadSurfaces()
    }

    static func resume(remainMs hint: Int64? = nil) async {
        adoptPausedAppSessionIfNeeded()
        var snap = currentSnapshot()
        if !snap.running, snap.remainMs <= 0 || !snap.active, let hint, hint > 0 {
            seedPausedSession(remainMs: hint, from: snap)
            snap = currentSnapshot()
        }
        guard !snap.running, snap.remainMs > 0, snap.active || snap.paused else { return }
        let remain = snap.remainMs
        let endAt = Date().addingTimeInterval(Double(remain) / 1000.0)
        let sceneId = snap.sceneId ?? "toilet"
        let title = snap.sceneTitle.isEmpty ? sceneTitle(for: sceneId) : snap.sceneTitle
        WidgetShared.saveSession(
            running: true,
            endAt: endAt,
            remainMs: remain,
            totalMs: max(snap.totalMs, remain),
            sceneId: sceneId,
            sceneTitle: title
        )
        persistAppSessionIfNeeded(
            running: true,
            endAt: endAt,
            totalMs: max(snap.totalMs, remain),
            remainMs: remain,
            sceneId: sceneId
        )
        let minutes = max(1, Int((Double(max(snap.totalMs, remain)) / 60_000.0).rounded()))
        scheduleFinishIfNeeded(endAt: endAt, sceneId: sceneId, minutes: minutes, sceneTitle: title)
        if isAppProcess {
            FinishAlarmService.syncWithCurrentSession()
        }
        await upsertLiveActivity(
            sceneId: sceneId,
            sceneTitle: title,
            endAt: endAt,
            remainMs: remain,
            running: true
        )
        reloadSurfaces()
    }

    static func reset() async {
        WidgetShared.clearSession()
        persistAppClearIfNeeded()
        cancelFinish()
        await endLiveActivities()
        reloadSurfaces()
    }

    static func reloadSurfaces() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        #if os(iOS) && !targetEnvironment(macCatalyst)
        ControlCenter.shared.reloadAllControls()
        #endif
        WidgetShared.postSurfaceDidChange()
    }

    static func currentSnapshot() -> WidgetShared.SessionSnapshot {
        var snap = WidgetShared.loadSession()
        if snap.running, let end = snap.endAt {
            snap.remainMs = max(0, Int64(end.timeIntervalSinceNow * 1000))
            if snap.remainMs <= 0 {
                snap.running = false
                snap.active = false
                snap.paused = false
            }
        }
        return snap
    }

    /// Phone UI can be paused while App Group flags drifted back to idle.
    private static func adoptPausedAppSessionIfNeeded() {
        guard isAppProcess else { return }
        let snap = WidgetShared.loadSession()
        if snap.running || ((snap.active || snap.paused) && snap.remainMs > 0) { return }
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "5min.session.running") != nil else { return }
        let running = defaults.bool(forKey: "5min.session.running")
        let remain = (defaults.object(forKey: "5min.session.remainMs") as? NSNumber)?.int64Value ?? 0
        let total = (defaults.object(forKey: "5min.session.totalMs") as? NSNumber)?.int64Value ?? 0
        guard !running, remain > 0, total > 0 else { return }
        let sceneId = defaults.string(forKey: "5min.session.sceneId")
        WidgetShared.saveSession(
            running: false,
            endAt: nil,
            remainMs: remain,
            totalMs: total,
            sceneId: sceneId,
            sceneTitle: sceneTitle(for: sceneId ?? "toilet")
        )
    }

    private static func seedPausedSession(remainMs: Int64, from snap: WidgetShared.SessionSnapshot) {
        let remain = max(0, remainMs)
        guard remain > 0 else { return }
        let sceneId = snap.sceneId ?? "toilet"
        let total = max(snap.totalMs, remain)
        WidgetShared.saveSession(
            running: false,
            endAt: nil,
            remainMs: remain,
            totalMs: total,
            sceneId: sceneId,
            sceneTitle: snap.sceneTitle.isEmpty ? sceneTitle(for: sceneId) : snap.sceneTitle
        )
        persistAppSessionIfNeeded(
            running: false,
            endAt: nil,
            totalMs: total,
            remainMs: remain,
            sceneId: sceneId
        )
    }

    static func sceneMinutes(_ sceneId: String) -> Int {
        let fallback = sceneId == "toilet" ? 5 : 3
        guard let url = Bundle.main.url(forResource: "scenes", withExtension: "json", subdirectory: "shared")
                ?? Bundle.main.url(forResource: "scenes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let scenes = obj["scenes"] as? [[String: Any]] else {
            return fallback
        }
        for scene in scenes {
            if (scene["id"] as? String) == sceneId {
                if let min = scene["min"] as? Int { return max(1, min) }
                if let min = scene["min"] as? NSNumber { return max(1, min.intValue) }
            }
        }
        return fallback
    }

    static func sceneTitle(for sceneId: String) -> String {
        let key: String
        switch sceneId {
        case "brush": key = "sceneBrushTitle"
        case "washHands": key = "sceneWashHandsTitle"
        default: key = "sceneToiletTitle"
        }
        return WidgetShared.localeText(key, fallback: WidgetShared.localeText("brandTitle", fallback: "Toilet Timer"))
    }

    private static var isAppProcess: Bool {
        Bundle.main.bundleIdentifier == appBundleId
    }

    private static func persistAppSessionIfNeeded(
        running: Bool,
        endAt: Date?,
        totalMs: Int64,
        remainMs: Int64,
        sceneId: String?
    ) {
        guard isAppProcess else { return }
        PrefsStoreBridge.saveRunningSession(
            running: running,
            endAt: endAt,
            totalMs: totalMs,
            remainMs: remainMs,
            sceneId: sceneId,
            updatedAt: WidgetShared.sessionUpdatedAt
        )
    }

    private static func persistAppClearIfNeeded() {
        guard isAppProcess else { return }
        PrefsStoreBridge.clearRunningSession(updatedAt: WidgetShared.sessionUpdatedAt)
    }

    private static func scheduleFinishIfNeeded(
        endAt: Date,
        sceneId: String,
        minutes: Int,
        sceneTitle: String
    ) {
        #if os(tvOS)
        _ = (endAt, sceneId, minutes, sceneTitle)
        return
        #else
        cancelFinish()
        // Widget / killed-app starts cannot own AlarmKit, so keep a notification fallback.
        let allowNotify = WidgetShared.finishNotify || (WidgetShared.finishAlarmKit && !isAppProcess)
        guard allowNotify else { return }
        let scene = WidgetShared.surfaceSceneTitle(sceneTitle)
        let vars = ["n": "\(minutes)", "scene": scene]
        var body = WidgetShared.localeText("notifyBody", fallback: "{scene} · {n} min")
        for (k, v) in vars {
            body = body.replacingOccurrences(of: "{\(k)}", with: v)
        }
        var title = WidgetShared.localeText("notifyTitle", fallback: "Time is up")
        title = title.replacingOccurrences(of: "{n}", with: "\(minutes)")
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let vibrateOnly = WidgetShared.focusVibrateOnly
        content.sound = (WidgetShared.finishTone && !vibrateOnly) ? .default : nil
        content.interruptionLevel = vibrateOnly ? .passive : .timeSensitive
        content.relevanceScore = 1.0
        content.categoryIdentifier = "chat.5min.app.timer.finish.category"
        content.userInfo = ["sceneId": sceneId]
        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: endAt
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let req = UNNotificationRequest(identifier: finishId, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req) { error in
            if error != nil {
                let interval = max(1, endAt.timeIntervalSinceNow)
                let fallback = UNNotificationRequest(
                    identifier: finishId,
                    content: content,
                    trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                )
                UNUserNotificationCenter.current().add(fallback)
            }
        }
        #endif
    }

    private static func cancelFinish() {
        #if os(tvOS)
        return
        #else
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [finishId])
        center.removeDeliveredNotifications(withIdentifiers: [finishId])
        #endif
        if isAppProcess {
            FinishAlarmService.cancel()
        }
    }

    private static func upsertLiveActivity(
        sceneId: String,
        sceneTitle: String,
        endAt: Date,
        remainMs: Int64,
        running: Bool
    ) async {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = TimerActivityAttributes.ContentState(
            endAt: endAt,
            remainMs: remainMs,
            running: running,
            sceneTitle: sceneTitle
        )
        if let existing = Activity<TimerActivityAttributes>.activities.first(where: {
            $0.activityState == .active || $0.activityState == .stale
        }) {
            await existing.update(.init(state: state, staleDate: running ? endAt : nil))
            return
        }
        for stale in Activity<TimerActivityAttributes>.activities {
            await stale.end(nil, dismissalPolicy: .immediate)
        }
        let attributes = TimerActivityAttributes(
            sceneId: sceneId.isEmpty ? "toilet" : sceneId,
            sceneTitle: sceneTitle
        )
        _ = try? Activity.request(
            attributes: attributes,
            content: .init(state: state, staleDate: running ? endAt : nil),
            pushType: nil
        )
        #endif
    }

    private static func updateLiveActivity(
        endAt: Date,
        remainMs: Int64,
        running: Bool,
        sceneTitle: String
    ) async {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        let state = TimerActivityAttributes.ContentState(
            endAt: endAt,
            remainMs: remainMs,
            running: running,
            sceneTitle: sceneTitle
        )
        for activity in Activity<TimerActivityAttributes>.activities {
            await activity.update(.init(state: state, staleDate: running ? endAt : nil))
        }
        #endif
    }

    private static func endLiveActivities() async {
        #if !os(iOS) || targetEnvironment(macCatalyst)
        return
        #else
        for activity in Activity<TimerActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        #endif
    }
}

/// App-process PrefsStore write-through. Widget extension has its own defaults and skips this.
private enum PrefsStoreBridge {
    static func saveRunningSession(
        running: Bool,
        endAt: Date?,
        totalMs: Int64,
        remainMs: Int64,
        sceneId: String?,
        updatedAt: TimeInterval
    ) {
        let defaults = UserDefaults.standard
        defaults.set(running, forKey: "5min.session.running")
        defaults.set(NSNumber(value: totalMs), forKey: "5min.session.totalMs")
        defaults.set(NSNumber(value: remainMs), forKey: "5min.session.remainMs")
        defaults.set(updatedAt, forKey: "5min.session.updatedAt")
        if let sceneId, !sceneId.isEmpty {
            defaults.set(sceneId, forKey: "5min.session.sceneId")
        } else {
            defaults.removeObject(forKey: "5min.session.sceneId")
        }
        if let endAt {
            defaults.set(endAt.timeIntervalSince1970, forKey: "5min.session.endAt")
        } else {
            defaults.removeObject(forKey: "5min.session.endAt")
        }
        defaults.removeObject(forKey: "5min.overtime.active")
    }

    static func clearRunningSession(updatedAt: TimeInterval) {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "5min.session.running")
        defaults.removeObject(forKey: "5min.session.endAt")
        defaults.removeObject(forKey: "5min.session.totalMs")
        defaults.removeObject(forKey: "5min.session.remainMs")
        defaults.removeObject(forKey: "5min.session.sceneId")
        defaults.set(updatedAt, forKey: "5min.session.updatedAt")
    }
}

/// Cross-process Darwin notify so a background intent can refresh the in-memory timer.
enum TimerSurfaceDarwin {
    private static var handler: (() -> Void)?
    private static var observing = false

    static func observe(_ callback: @escaping () -> Void) {
        handler = callback
        guard !observing else { return }
        observing = true
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            { _, _, _, _, _ in
                DispatchQueue.main.async {
                    TimerSurfaceDarwin.handler?()
                }
            },
            WidgetShared.surfaceDarwinName,
            nil,
            .deliverImmediately
        )
    }
}
