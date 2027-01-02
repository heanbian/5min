import Foundation

#if canImport(WatchConnectivity) && os(iOS) && !targetEnvironment(macCatalyst)
import WatchConnectivity

/// iPhone is the timer source of truth. Watch sends commands; this bridge applies them.
final class WatchSessionBridge: NSObject, WCSessionDelegate {
    static let shared = WatchSessionBridge()

    private override init() {
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        NotificationCenter.default.addObserver(
            forName: WidgetShared.surfaceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.pushSnapshot()
        }
    }

    func pushSnapshot() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired else { return }
        let payload = Self.snapshotPayload()
        try? session.updateApplicationContext(payload)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: { _ in })
        }
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if activationState == .activated {
            pushSnapshot()
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { await handle(message) }
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        Task { @MainActor in
            await handle(message)
            replyHandler(Self.snapshotPayload())
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            await handle(applicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in
            await handle(userInfo)
        }
    }

    private func handle(_ message: [String: Any]) async {
        let cmd = (message["cmd"] as? String)?.lowercased() ?? ""
        let remainHint = Self.int64Value(message["remainMs"])
        switch cmd {
        case "toggle":
            if WidgetShared.privacyAccepted {
                _ = await TimerSurfaceController.toggle()
            }
        case "start":
            if WidgetShared.privacyAccepted {
                let raw = (message["sceneId"] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let sceneId = WidgetShared.isPlausibleSceneId(raw) ? raw : "toilet"
                _ = await TimerSurfaceController.startScene(sceneId)
            }
        case "pause":
            await TimerSurfaceController.pause(remainMs: remainHint)
        case "resume":
            await TimerSurfaceController.resume(remainMs: remainHint)
        case "reset":
            await TimerSurfaceController.reset()
        case "snapshot", "":
            break
        default:
            break
        }
        pushSnapshot()
    }

    static func snapshotPayload() -> [String: Any] {
        let snap = TimerSurfaceController.currentSnapshot()
        let paused = snap.paused || (snap.active && !snap.running && snap.remainMs > 0)
        var payload: [String: Any] = [
            "running": snap.running,
            "paused": paused,
            "active": snap.active || paused,
            "remainMs": NSNumber(value: snap.remainMs),
            "privacyAccepted": WidgetShared.privacyAccepted,
            "showSceneNames": WidgetShared.showSceneNames,
            "brandSafe": WidgetShared.localeText("liveViewBrandSafe", fallback: "Toilet Timer"),
        ]
        if let endAt = snap.endAt {
            payload["endAt"] = endAt.timeIntervalSince1970
        }
        if let sceneId = snap.sceneId, WidgetShared.isPlausibleSceneId(sceneId) {
            payload["sceneId"] = sceneId
        }
        if WidgetShared.showSceneNames {
            payload["sceneTitle"] = snap.sceneTitle
        }
        return payload
    }

    private static func int64Value(_ raw: Any?) -> Int64? {
        if let n = raw as? NSNumber { return n.int64Value }
        if let n = raw as? Int64 { return n }
        if let n = raw as? Int { return Int64(n) }
        if let n = raw as? Double { return Int64(n) }
        return nil
    }
}

#else

enum WatchSessionBridge {
    static let shared = WatchSessionBridgeBox()
}

final class WatchSessionBridgeBox {
    func activate() {}
    func pushSnapshot() {}
}

#endif
