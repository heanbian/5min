import Foundation
import UserNotifications

enum NotificationService {
    static let finishId = "chat.5min.app.timer.finish"
    static let finishCategoryId = "chat.5min.app.timer.finish.category"
    static let againActionId = "again"

    /// Install delegate so banners also appear while the app is in the foreground.
    static func configure() {
        #if os(tvOS)
        // tvOS cannot present local notification title, body, or sound.
        return
        #else
        let center = UNUserNotificationCenter.current()
        if center.delegate == nil {
            center.delegate = NotificationCenterDelegate.shared
        }
        registerFinishCategory()
        #endif
    }

    static func registerFinishCategory() {
        #if os(tvOS)
        return
        #else
        let again = UNNotificationAction(
            identifier: againActionId,
            title: WidgetShared.localeText("again", fallback: "Again"),
            options: []
        )
        let category = UNNotificationCategory(
            identifier: finishCategoryId,
            actions: [again],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
        #endif
    }

    @MainActor
    @discardableResult
    static func requestPermission() async -> Bool {
        #if os(tvOS)
        return false
        #else
        configure()
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
        #endif
    }

    /// Request authorization if needed, then return on the main actor.
    @MainActor
    static func ensureAuthorized() async {
        #if os(tvOS)
        return
        #else
        configure()
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return
        case .notDetermined:
            _ = await requestPermission()
        case .denied:
            return
        @unknown default:
            return
        }
        #endif
    }

    static func scheduleFinish(
        at endAt: Date,
        title: String,
        body: String,
        withSound: Bool = true,
        sceneId: String? = nil
    ) {
        #if os(tvOS)
        _ = (endAt, title, body, withSound, sceneId)
        return
        #else
        cancelFinish()
        configure()
        let content = finishContent(title: title, body: body, withSound: withSound, sceneId: sceneId)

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

    static func presentNow(title: String, body: String, withSound: Bool = true, sceneId: String? = nil) {
        #if os(tvOS)
        _ = (title, body, withSound, sceneId)
        return
        #else
        configure()
        let content = finishContent(title: title, body: body, withSound: withSound, sceneId: sceneId)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.15, repeats: false)
        let req = UNNotificationRequest(
            identifier: "\(finishId).now.\(Int(Date().timeIntervalSince1970 * 1000))",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(req)
        #endif
    }

    static func cancelFinish() {
        #if os(tvOS)
        return
        #else
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [finishId])
        center.removeDeliveredNotifications(withIdentifiers: [finishId])
        #endif
    }

    static func finishContent(
        title: String,
        body: String,
        withSound: Bool,
        sceneId: String?
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        #if os(tvOS)
        _ = (title, body, withSound, sceneId)
        return content
        #else
        content.title = title
        content.body = body
        let vibrateOnly = WidgetShared.focusVibrateOnly
        content.sound = (withSound && !vibrateOnly) ? .default : nil
        content.interruptionLevel = vibrateOnly ? .passive : .timeSensitive
        content.relevanceScore = 1.0
        content.categoryIdentifier = finishCategoryId
        let resolved = (sceneId?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        } ?? WidgetShared.lastSceneId ?? WidgetShared.sessionSceneId ?? "toilet"
        content.userInfo = ["sceneId": resolved]
        return content
        #endif
    }

    /// Restart the last scene after the finish banner action. Requires privacy consent.
    static func handleAgainAction(sceneId: String?) async {
        guard WidgetShared.privacyAccepted else { return }
        let raw = sceneId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let id: String
        if WidgetShared.isPlausibleSceneId(raw) {
            id = raw
        } else if let last = WidgetShared.lastSceneId, WidgetShared.isPlausibleSceneId(last) {
            id = last
        } else {
            id = "toilet"
        }
        _ = await TimerSurfaceController.startScene(id)
    }

    // MARK: - Daily revisit nudge

    static let nudgeIdPrefix = "chat.5min.app.nudge"

    /// Schedule weekly-repeating nudges for matching weekdays at `nudgeHour`.
    /// Skips today's weekday when a session was already recorded today.
    static func scheduleDailyNudge(title: String, body: String) {
        #if os(tvOS)
        _ = (title, body)
        return
        #else
        cancelDailyNudge()
        guard RetentionFeatures.getNudgeEnabled() else { return }
        configure()
        // Shift past quiet hours so daily revisit nudges never fire in the window.
        let hour = RetentionFeatures.effectiveNudgeHour()
        let weekdays = RetentionFeatures.matchingCalendarWeekdays()
        let todayCount = HistoryStore.shared.todayStats().count
        let todayWeekday = Calendar.current.component(.weekday, from: Date())

        for wd in weekdays {
            if wd == todayWeekday && todayCount > 0 { continue }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            content.interruptionLevel = .passive

            var comps = DateComponents()
            comps.weekday = wd
            comps.hour = hour
            comps.minute = 0
            comps.second = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let id = "\(nudgeIdPrefix).\(wd)"
            let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(req)
        }
        #endif
    }

    static func cancelDailyNudge() {
        #if os(tvOS)
        return
        #else
        let center = UNUserNotificationCenter.current()
        let ids = (1...7).map { "\(nudgeIdPrefix).\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
        #endif
    }

    /// Refresh nudge schedule from current prefs + locale strings.
    static func refreshDailyNudge(title: String, body: String) {
        if RetentionFeatures.getNudgeEnabled() {
            scheduleDailyNudge(title: title, body: body)
        } else {
            cancelDailyNudge()
        }
    }
}

#if !os(tvOS)
private final class NotificationCenterDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationCenterDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        if WidgetShared.focusVibrateOnly {
            [.banner, .list]
        } else {
            [.banner, .sound, .list]
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == NotificationService.againActionId else { return }
        let sceneId = response.notification.request.content.userInfo["sceneId"] as? String
        await NotificationService.handleAgainAction(sceneId: sceneId)
    }
}
#endif
