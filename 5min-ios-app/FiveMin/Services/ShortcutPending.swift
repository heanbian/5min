import Foundation

/// In-process / deep-link handoff for widget / App Intent scene start (mirrors Android ShortcutPending).
enum ShortcutPending {
    private static let key = "5min.pendingSceneId"
    private static let startKey = "5min.pendingStart"
    private static var memoryScene: String?
    private static var memoryStart = true

    static func offer(_ id: String, autoStart: Bool = true) {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard WidgetShared.isPlausibleSceneId(trimmed) else { return }
        memoryScene = trimmed
        memoryStart = autoStart
        UserDefaults.standard.set(trimmed, forKey: key)
        UserDefaults.standard.set(autoStart, forKey: startKey)
        WidgetShared.setPendingScene(trimmed, autoStart: autoStart)
    }

    static func offer(url: URL) {
        if let scene = WidgetShared.sceneId(from: url) {
            offer(scene, autoStart: WidgetShared.shouldAutoStart(from: url))
        }
    }

    static func take() -> (scene: String, autoStart: Bool)? {
        if let mem = memoryScene {
            let start = memoryStart
            memoryScene = nil
            memoryStart = true
            UserDefaults.standard.removeObject(forKey: key)
            UserDefaults.standard.removeObject(forKey: startKey)
            _ = WidgetShared.takePendingScene()
            return (mem, start)
        }
        if let stored = UserDefaults.standard.string(forKey: key), !stored.isEmpty {
            let start = UserDefaults.standard.object(forKey: startKey) as? Bool ?? true
            UserDefaults.standard.removeObject(forKey: key)
            UserDefaults.standard.removeObject(forKey: startKey)
            _ = WidgetShared.takePendingScene()
            return (stored, start)
        }
        return WidgetShared.takePendingScene()
    }
}
