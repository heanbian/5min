import Foundation

/// Watch-local App Group snapshot for the wrist app and complications.
enum WatchTimerStore {
    static let appGroupId = "group.chat.5min.app"
    static let runningKey = "watch.timerRunning"
    static let pausedKey = "watch.timerPaused"
    static let remainMsKey = "watch.timerRemainMs"
    static let endAtKey = "watch.timerEndAt"
    static let brandKey = "watch.brandSafe"
    static let finishedKey = "watch.timerFinished"
    static let sceneIdKey = "watch.sceneId"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }

    struct Snapshot {
        var running: Bool
        var paused: Bool
        var remainMs: Int64
        var endAt: Date?
        var brandSafe: String
        var finished: Bool
        var sceneId: String
    }

    static func save(_ snap: Snapshot) {
        defaults.set(snap.running, forKey: runningKey)
        defaults.set(snap.paused, forKey: pausedKey)
        defaults.set(max(0, snap.remainMs), forKey: remainMsKey)
        defaults.set(snap.brandSafe, forKey: brandKey)
        defaults.set(snap.finished, forKey: finishedKey)
        defaults.set(snap.sceneId, forKey: sceneIdKey)
        if let endAt = snap.endAt {
            defaults.set(endAt.timeIntervalSince1970, forKey: endAtKey)
        } else {
            defaults.removeObject(forKey: endAtKey)
        }
    }

    static func load() -> Snapshot {
        let endRaw = defaults.double(forKey: endAtKey)
        let endAt = endRaw > 0 ? Date(timeIntervalSince1970: endRaw) : nil
        var remain = (defaults.object(forKey: remainMsKey) as? NSNumber)?.int64Value
            ?? Int64(defaults.integer(forKey: remainMsKey))
        let running = defaults.bool(forKey: runningKey)
        if running, let endAt {
            remain = max(0, Int64(endAt.timeIntervalSinceNow * 1000))
        }
        let brand = defaults.string(forKey: brandKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let scene = defaults.string(forKey: sceneIdKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return Snapshot(
            running: running && remain > 0,
            paused: defaults.bool(forKey: pausedKey) && remain > 0,
            remainMs: max(0, remain),
            endAt: endAt,
            brandSafe: brand.isEmpty ? "Toilet Timer" : brand,
            finished: defaults.bool(forKey: finishedKey),
            sceneId: scene.isEmpty ? "toilet" : scene
        )
    }
}
