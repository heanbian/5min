import AppIntents
import Foundation

#if os(iOS) && !targetEnvironment(macCatalyst)

struct PauseTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.pauseTimer.title"
    static var description = IntentDescription("intent.pauseTimer.description")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        await TimerSurfaceController.pause()
        return .result()
    }
}

struct ResumeTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.resumeTimer.title"
    static var description = IntentDescription("intent.resumeTimer.description")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        await TimerSurfaceController.resume()
        return .result()
    }
}

struct ResetTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.resetTimer.title"
    static var description = IntentDescription("intent.resetTimer.description")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        await TimerSurfaceController.reset()
        return .result()
    }
}

/// Control Center / lock widget: start toilet 5 min, or pause / resume an active session.
struct ToggleTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.toggleTimer.title"
    static var description = IntentDescription("intent.toggleTimer.description")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        if !WidgetShared.privacyAccepted {
            WidgetShared.setPendingScene("toilet", autoStart: true)
            return .result()
        }
        _ = await TimerSurfaceController.toggle()
        return .result()
    }
}

/// Start the toilet scene without requiring the user to stay in the app.
struct StartToiletSurfaceIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "intent.startToiletSurface.title"
    static var description = IntentDescription("intent.startToiletSurface.description")
    static var openAppWhenRun = false
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        if !WidgetShared.privacyAccepted {
            WidgetShared.setPendingScene("toilet", autoStart: true)
            return .result()
        }
        _ = await TimerSurfaceController.startScene("toilet")
        return .result()
    }
}

#else

struct PauseTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.pauseTimer.title"
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult {
        await TimerSurfaceController.pause()
        return .result()
    }
}

struct ResumeTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.resumeTimer.title"
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult {
        await TimerSurfaceController.resume()
        return .result()
    }
}

struct ResetTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.resetTimer.title"
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult {
        await TimerSurfaceController.reset()
        return .result()
    }
}

struct ToggleTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.toggleTimer.title"
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult {
        _ = await TimerSurfaceController.toggle()
        return .result()
    }
}

struct StartToiletSurfaceIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.startToiletSurface.title"
    static var openAppWhenRun = false
    func perform() async throws -> some IntentResult {
        _ = await TimerSurfaceController.startScene("toilet")
        return .result()
    }
}

#endif
