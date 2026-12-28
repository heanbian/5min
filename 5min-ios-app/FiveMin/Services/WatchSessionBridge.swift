import Foundation

#if canImport(WatchConnectivity) && !targetEnvironment(macCatalyst)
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
        guard session.activationState == .activated else { return }
        let payload = Self.snapshotPayload()
        try? session.updateApplicationContext(payload)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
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
        Task {
            await handle(message)
            replyHandler(Self.snapshotPayload())
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { await handle(applicationContext) }
    }

    private func handle(_ message: [String: Any]) async {
        let cmd = (message["cmd"] as? String)?.lowercased() ?? ""
        switch cmd {
        case "toggle":
            if WidgetShared.privacyAccepted {
                _ = await TimerSurfaceController.toggle()
            }
        case "start":
            if WidgetShared.privacyAccepted {
                _ = await TimerSurfaceController.startScene("toilet")
            }
        case "pause":
            await TimerSurfaceController.pause()
        case "resume":
            await TimerSurfaceController.resume()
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
        var payload: [String: Any] = [
            "running": snap.running,
            "paused": snap.paused,
            "active": snap.active,
            "remainMs": snap.remainMs,
            "privacyAccepted": WidgetShared.privacyAccepted,
            "showSceneNames": WidgetShared.showSceneNames,
            "brandSafe": WidgetShared.localeText("liveViewBrandSafe", fallback: "Toilet Timer"),
        ]
        if let endAt = snap.endAt {
            payload["endAt"] = endAt.timeIntervalSince1970
        }
        if WidgetShared.showSceneNames {
            payload["sceneTitle"] = snap.sceneTitle
        }
        return payload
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
