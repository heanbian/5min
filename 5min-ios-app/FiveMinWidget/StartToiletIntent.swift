import AppIntents
import Foundation

/// iOS 18+: open via `OpenURLIntent` and queue the toilet scene (auto-start).
struct StartToiletIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startToilet.title"
    static var description = IntentDescription("intent.startToilet.description")

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        WidgetShared.setPendingScene("toilet", autoStart: true)
        return .result(opensIntent: OpenURLIntent(WidgetShared.startURL(scene: "toilet", autoStart: true)))
    }
}

/// Queue the brushing-teeth scene (`brush`) and auto-start.
struct StartBrushIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startBrush.title"
    static var description = IntentDescription("intent.startBrush.description")

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        WidgetShared.setPendingScene("brush", autoStart: true)
        return .result(opensIntent: OpenURLIntent(WidgetShared.startURL(scene: "brush", autoStart: true)))
    }
}

/// Queue wash-hands (`washHands`) and auto-start.
struct StartWashHandsIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startWashHands.title"
    static var description = IntentDescription("intent.startWashHands.description")

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        WidgetShared.setPendingScene("washHands", autoStart: true)
        return .result(opensIntent: OpenURLIntent(WidgetShared.startURL(scene: "washHands", autoStart: true)))
    }
}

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
    }
}
