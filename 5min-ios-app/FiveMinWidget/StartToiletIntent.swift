import AppIntents
import Foundation

#if os(iOS) && !targetEnvironment(macCatalyst)

/// Background start: no app open. Privacy must already be accepted.
struct StartToiletIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.startToilet.title"
    static var description = IntentDescription("intent.startToilet.description")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        await startBackgroundScene("toilet")
        return .result()
    }
}

struct StartBrushIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.startBrush.title"
    static var description = IntentDescription("intent.startBrush.description")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        await startBackgroundScene("brush")
        return .result()
    }
}

struct StartWashHandsIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.startWashHands.title"
    static var description = IntentDescription("intent.startWashHands.description")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        await startBackgroundScene("washHands")
        return .result()
    }
}

private func startBackgroundScene(_ sceneId: String) async {
    if !WidgetShared.privacyAccepted {
        WidgetShared.setPendingScene(sceneId, autoStart: false)
        return
    }
    _ = await TimerSurfaceController.startScene(sceneId)
}

#else

struct StartToiletIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startToilet.title"
    static var description = IntentDescription("intent.startToilet.description")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerSurfaceController.startScene("toilet")
        return .result()
    }
}

struct StartBrushIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startBrush.title"
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerSurfaceController.startScene("brush")
        return .result()
    }
}

struct StartWashHandsIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startWashHands.title"
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        _ = await TimerSurfaceController.startScene("washHands")
        return .result()
    }
}

#endif

struct FiveMinAppShortcuts: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartToiletIntent(),
            phrases: [
                "Start Toilet Timer in \(.applicationName)",
                "Start \(.applicationName) toilet",
                "用\(.applicationName)开始如厕",
                "打开\(.applicationName)如厕计时"
            ],
            shortTitle: LocalizedStringResource("shortcut.startToilet"),
            systemImageName: "timer"
        )
        AppShortcut(
            intent: StartBrushIntent(),
            phrases: [
                "Start brushing in \(.applicationName)",
                "Brush teeth with \(.applicationName)",
                "用\(.applicationName)开始刷牙",
                "打开\(.applicationName)刷牙计时"
            ],
            shortTitle: LocalizedStringResource("shortcut.startBrush"),
            systemImageName: "face.smiling"
        )
        AppShortcut(
            intent: StartWashHandsIntent(),
            phrases: [
                "Start washing hands in \(.applicationName)",
                "Wash hands with \(.applicationName)",
                "用\(.applicationName)开始洗手",
                "打开\(.applicationName)洗手计时"
            ],
            shortTitle: LocalizedStringResource("shortcut.startWashHands"),
            systemImageName: "drop"
        )
        AppShortcut(
            intent: ToggleTimerIntent(),
            phrases: [
                "Toggle \(.applicationName)",
                "Start or pause \(.applicationName)",
                "用\(.applicationName)开始或暂停"
            ],
            shortTitle: LocalizedStringResource("shortcut.toggleTimer"),
            systemImageName: "playpause"
        )
        AppShortcut(
            intent: PauseTimerIntent(),
            phrases: [
                "Pause \(.applicationName)",
                "用\(.applicationName)暂停计时"
            ],
            shortTitle: LocalizedStringResource("shortcut.pauseTimer"),
            systemImageName: "pause"
        )
        AppShortcut(
            intent: ResumeTimerIntent(),
            phrases: [
                "Resume \(.applicationName)",
                "用\(.applicationName)继续计时"
            ],
            shortTitle: LocalizedStringResource("shortcut.resumeTimer"),
            systemImageName: "play"
        )
    }
}
