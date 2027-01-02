import Foundation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
import AlarmKit
import AppIntents
#endif

/// Optional iOS 26+ finish alarm. Falls back to the existing local notification.
enum FinishAlarmService {
    static var isSupported: Bool {
        #if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
        true
        #else
        false
        #endif
    }

    @MainActor
    static var isAuthorized: Bool {
        #if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
        AlarmManager.shared.authorizationState == .authorized
        #else
        false
        #endif
    }

    @MainActor
    static func requestAuthorization() async -> Bool {
        #if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
        if isAuthorized { return true }
        do {
            let state = try await AlarmManager.shared.requestAuthorization()
            return state == .authorized
        } catch {
            return false
        }
        #else
        return false
        #endif
    }

    /// Schedule a one-shot finish alarm when the preference is on.
    /// Returns true when AlarmKit owns the finish alert.
    @discardableResult
    static func scheduleIfEnabled(endAt: Date, sceneId: String) async -> Bool {
        #if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
        guard WidgetShared.finishAlarmKit else {
            cancel()
            return false
        }
        guard !WidgetShared.focusVibrateOnly else {
            cancel()
            return false
        }
        guard endAt.timeIntervalSinceNow > 0.5 else { return false }

        let manager = AlarmManager.shared
        var authorized = manager.authorizationState == .authorized
        if manager.authorizationState == .notDetermined {
            authorized = await requestAuthorization()
        }
        guard authorized else {
            cancel()
            return false
        }

        cancel()
        let id = UUID()
        let titleText = WidgetShared.localeText("notifyTitle", fallback: "Time is up")
        let title = LocalizedStringResource(stringLiteral: titleText)
        let again = AlarmButton(
            text: LocalizedStringResource(
                stringLiteral: WidgetShared.localeText("again", fallback: "Again")
            ),
            textColor: .white,
            systemImageName: "arrow.clockwise"
        )
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(
                title: title,
                secondaryButton: again,
                secondaryButtonBehavior: .custom
            )
        } else {
            let stop = AlarmButton(
                text: LocalizedStringResource(
                    stringLiteral: WidgetShared.localeText("reset", fallback: "Stop")
                ),
                textColor: .white,
                systemImageName: "stop.fill"
            )
            alert = AlarmPresentation.Alert(
                title: title,
                stopButton: stop,
                secondaryButton: again,
                secondaryButtonBehavior: .custom
            )
        }
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: FinishAlarmMetadata(sceneId: sceneId),
            tintColor: WidgetPalette.brand
        )
        let configuration = AlarmManager.AlarmConfiguration.alarm(
            schedule: .fixed(endAt),
            attributes: attributes,
            stopIntent: StopFinishAlarmIntent(),
            secondaryIntent: AgainFinishAlarmIntent(sceneId: sceneId)
        )
        do {
            _ = try await manager.schedule(id: id, configuration: configuration)
            WidgetShared.finishAlarmId = id.uuidString
            return true
        } catch {
            WidgetShared.finishAlarmId = nil
            return false
        }
        #else
        _ = (endAt, sceneId)
        return false
        #endif
    }

    static func cancel() {
        #if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
        let manager = AlarmManager.shared
        if let raw = WidgetShared.finishAlarmId, let id = UUID(uuidString: raw) {
            try? manager.cancel(id: id)
            try? manager.stop(id: id)
        }
        WidgetShared.finishAlarmId = nil
        if let alarms = try? manager.alarms {
            for alarm in alarms {
                try? manager.cancel(id: alarm.id)
                try? manager.stop(id: alarm.id)
            }
        }
        #endif
    }

    /// Keep a running session armed after a surface start the app later observes.
    static func syncWithCurrentSession() {
        let snap = WidgetShared.loadSession()
        guard snap.running, let endAt = snap.endAt, endAt.timeIntervalSinceNow > 0.5 else {
            cancel()
            return
        }
        let sceneId = snap.sceneId ?? "toilet"
        Task {
            let owned = await scheduleIfEnabled(endAt: endAt, sceneId: sceneId)
            if owned {
                cancelPendingFinishNotification()
            } else if WidgetShared.finishAlarmKit && !WidgetShared.finishNotify {
                // AlarmKit failed: restore a local notification so the finish is not silent.
                scheduleFallbackNotification(endAt: endAt, sceneId: sceneId)
            }
        }
    }

    static func scheduleFallbackNotification(endAt: Date, sceneId: String) {
        #if os(tvOS)
        _ = (endAt, sceneId)
        #else
        guard endAt.timeIntervalSinceNow > 0.5 else { return }
        let minutes = max(1, fallbackSceneMinutes(sceneId))
        let scene = WidgetShared.surfaceSceneTitle(fallbackSceneTitle(sceneId))
        var body = WidgetShared.localeText("notifyBody", fallback: "{scene} · {n} min")
        body = body.replacingOccurrences(of: "{n}", with: "\(minutes)")
        body = body.replacingOccurrences(of: "{scene}", with: scene)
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
        let interval = max(1, endAt.timeIntervalSinceNow)
        let req = UNNotificationRequest(
            identifier: "chat.5min.app.timer.finish",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        UNUserNotificationCenter.current().add(req)
        #endif
    }

    private static func cancelPendingFinishNotification() {
        #if os(tvOS)
        return
        #else
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["chat.5min.app.timer.finish"])
        #endif
    }

    private static func fallbackSceneMinutes(_ sceneId: String) -> Int {
        let fallback = sceneId == "toilet" ? 5 : 3
        guard let url = Bundle.main.url(forResource: "scenes", withExtension: "json", subdirectory: "shared")
                ?? Bundle.main.url(forResource: "scenes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let scenes = obj["scenes"] as? [[String: Any]] else {
            return fallback
        }
        for scene in scenes where (scene["id"] as? String) == sceneId {
            if let min = scene["min"] as? Int { return max(1, min) }
            if let min = scene["min"] as? NSNumber { return max(1, min.intValue) }
        }
        return fallback
    }

    private static func fallbackSceneTitle(_ sceneId: String) -> String {
        let key: String
        switch sceneId {
        case "brush": key = "sceneBrushTitle"
        case "washHands": key = "sceneWashHandsTitle"
        default: key = "sceneToiletTitle"
        }
        return WidgetShared.localeText(key, fallback: WidgetShared.localeText("brandTitle", fallback: "Toilet Timer"))
    }
}

#if canImport(AlarmKit) && os(iOS) && !targetEnvironment(macCatalyst)
struct FinishAlarmMetadata: AlarmMetadata {
    var sceneId: String
}

struct StopFinishAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.resetTimer.title"
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        FinishAlarmService.cancel()
        return .result()
    }
}

struct AgainFinishAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "again"
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "scene")
    var sceneId: String

    init() {
        sceneId = WidgetShared.lastSceneId ?? "toilet"
    }

    init(sceneId: String) {
        self.sceneId = sceneId
    }

    func perform() async throws -> some IntentResult {
        FinishAlarmService.cancel()
        guard WidgetShared.privacyAccepted else { return .result() }
        let id = WidgetShared.isPlausibleSceneId(sceneId) ? sceneId : (WidgetShared.lastSceneId ?? "toilet")
        _ = await TimerSurfaceController.startScene(id)
        return .result()
    }
}
#endif
