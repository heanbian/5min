import Foundation
import WatchConnectivity
import WatchKit
import WidgetKit

@MainActor
final class WatchTimerModel: NSObject, ObservableObject, WCSessionDelegate {
    @Published var remainMs: Int64 = 5 * 60 * 1000
    @Published var running = false
    @Published var paused = false
    @Published var brandSafe = "Toilet Timer"
    @Published var phoneReachable = false
    @Published var privacyAccepted = true

    private var endAt: Date?
    private var tickTask: Task<Void, Never>?
    private var localOnly = false
    private var hapticPlayed = false
    private var runtimeSession: WKExtendedRuntimeSession?
    private var commandSerial = 0
    private var awaitingRemote = false

    var startLabel: String {
        if running { return locale("pause", fallback: "Pause") }
        if paused, remainMs > 0 { return locale("resume", fallback: "Resume") }
        return locale("start", fallback: "Start")
    }

    func activate() {
        apply(WatchTimerStore.load())
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        requestSnapshot()
    }

    func toggle() {
        if running {
            sendOrLocal("pause")
        } else if paused, remainMs > 0 {
            sendOrLocal("resume")
        } else {
            sendOrLocal("start")
        }
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.phoneReachable = session.isReachable
            self.requestSnapshot()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.phoneReachable = session.isReachable
            if session.isReachable {
                self.requestSnapshot()
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            self.applyRemoteIfAuthoritative(message)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            self.applyRemoteIfAuthoritative(applicationContext)
        }
    }

    private func requestSnapshot() {
        guard WCSession.default.activationState == .activated else { return }
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(["cmd": "snapshot"], replyHandler: { payload in
                Task { @MainActor in
                    self.applyRemoteIfAuthoritative(payload)
                }
            }, errorHandler: { _ in })
        }
    }

    private func sendOrLocal(_ cmd: String) {
        // Wrist control must respond immediately. Waiting on the phone reply made
        // 继续 look dead whenever the companion never answered.
        applyLocal(cmd)
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated,
              WCSession.default.isReachable else {
            localOnly = true
            queueCommand(cmd)
            return
        }
        localOnly = false
        awaitingRemote = true
        commandSerial += 1
        let serial = commandSerial
        let payload = commandPayload(cmd)
        WCSession.default.sendMessage(payload, replyHandler: { reply in
            Task { @MainActor in
                guard serial == self.commandSerial else { return }
                self.awaitingRemote = false
                self.reconcile(cmd, reply)
            }
        }, errorHandler: { _ in
            Task { @MainActor in
                guard serial == self.commandSerial else { return }
                self.awaitingRemote = false
                self.localOnly = true
                self.queueCommand(cmd)
            }
        })
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard serial == self.commandSerial, self.awaitingRemote else { return }
            self.awaitingRemote = false
            self.localOnly = true
            self.queueCommand(cmd)
        }
    }

    private func commandPayload(_ cmd: String) -> [String: Any] {
        [
            "cmd": cmd,
            "remainMs": NSNumber(value: remainMs),
            "running": running,
            "paused": paused,
        ]
    }

    private func queueCommand(_ cmd: String) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(commandPayload(cmd))
    }

    private func reconcile(_ cmd: String, _ payload: [String: Any]) {
        privacyAccepted = Self.boolValue(payload["privacyAccepted"]) ?? privacyAccepted
        if let brand = payload["brandSafe"] as? String, !brand.isEmpty {
            brandSafe = brand
        }
        let remoteRunning = Self.boolValue(payload["running"]) ?? false
        let remotePaused = Self.boolValue(payload["paused"]) ?? false
        let remoteRemain = Self.int64Value(payload["remainMs"]) ?? remainMs
        let matched: Bool
        switch cmd {
        case "start", "resume":
            matched = remoteRunning && remoteRemain > 0
        case "pause":
            matched = !remoteRunning && remotePaused && remoteRemain > 0
        default:
            matched = true
        }
        if matched {
            localOnly = false
            applyRemote(payload)
        } else {
            localOnly = true
        }
    }

    private func applyRemoteIfAuthoritative(_ payload: [String: Any]) {
        if awaitingRemote { return }
        let remoteRunning = Self.boolValue(payload["running"]) ?? false
        let remotePaused = Self.boolValue(payload["paused"]) ?? false
        let remoteRemain = Self.int64Value(payload["remainMs"]) ?? 0
        let remoteActive = remoteRunning || (remotePaused && remoteRemain > 0)
        // Keep a wrist-only countdown when the phone is idle or the reply never landed.
        if localOnly, (running || paused), !remoteActive { return }
        applyRemote(payload)
    }

    private func applyRemote(_ payload: [String: Any]) {
        localOnly = false
        privacyAccepted = Self.boolValue(payload["privacyAccepted"]) ?? privacyAccepted
        if let brand = payload["brandSafe"] as? String, !brand.isEmpty {
            brandSafe = brand
        }
        running = Self.boolValue(payload["running"]) ?? false
        paused = (Self.boolValue(payload["paused"]) ?? false) && !running
        if let n = Self.int64Value(payload["remainMs"]) {
            remainMs = max(0, n)
        }
        if paused, remainMs <= 0 {
            paused = false
        }
        if running, remainMs <= 0 {
            running = false
        }
        if let end = payload["endAt"] as? Double, end > 0 {
            endAt = Date(timeIntervalSince1970: end)
        } else if let end = payload["endAt"] as? NSNumber, end.doubleValue > 0 {
            endAt = Date(timeIntervalSince1970: end.doubleValue)
        } else if running {
            endAt = Date().addingTimeInterval(Double(remainMs) / 1000.0)
        } else {
            endAt = nil
        }
        persistAndTick()
    }

    private func applyLocal(_ cmd: String) {
        localOnly = true
        switch cmd {
        case "start":
            remainMs = 5 * 60 * 1000
            endAt = Date().addingTimeInterval(5 * 60)
            running = true
            paused = false
            hapticPlayed = false
        case "pause":
            if let endAt {
                remainMs = max(0, Int64(endAt.timeIntervalSinceNow * 1000))
            }
            running = false
            paused = remainMs > 0
            self.endAt = nil
        case "resume":
            guard remainMs > 0 else { return }
            endAt = Date().addingTimeInterval(Double(remainMs) / 1000.0)
            running = true
            paused = false
        default:
            break
        }
        persistAndTick()
    }

    private func persistAndTick() {
        if running { startRuntime() } else { stopRuntime() }
        if running, tickTask == nil {
            tickTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    await MainActor.run { self?.tick() }
                }
            }
        }
        if !running {
            tickTask?.cancel()
            tickTask = nil
        }
        persist()
    }

    private func tick() {
        guard running, let endAt else { return }
        remainMs = max(0, Int64(endAt.timeIntervalSinceNow * 1000))
        if remainMs <= 0 {
            running = false
            paused = false
            self.endAt = nil
            tickTask?.cancel()
            tickTask = nil
            stopRuntime()
            if !hapticPlayed {
                hapticPlayed = true
                WKInterfaceDevice.current().play(.notification)
            }
            persist(finished: true)
            return
        }
        persist()
    }

    private func persist(finished: Bool = false) {
        WatchTimerStore.save(
            .init(
                running: running,
                paused: paused,
                remainMs: remainMs,
                endAt: running ? endAt : nil,
                brandSafe: brandSafe,
                finished: finished
            )
        )
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func apply(_ snap: WatchTimerStore.Snapshot) {
        running = snap.running
        paused = snap.paused
        remainMs = snap.remainMs > 0 ? snap.remainMs : 5 * 60 * 1000
        endAt = snap.endAt
        brandSafe = snap.brandSafe
        persistAndTick()
    }

    private func startRuntime() {
        if runtimeSession == nil {
            runtimeSession = WKExtendedRuntimeSession()
        }
        runtimeSession?.start()
    }

    private func stopRuntime() {
        runtimeSession?.invalidate()
        runtimeSession = nil
    }

    private func locale(_ key: String, fallback: String) -> String {
        let code = Locale.preferredLanguages.first ?? "zh-CN"
        let pack: String
        if code.lowercased().hasPrefix("zh-hant") || code.lowercased().contains("zh-tw") {
            pack = "zh-TW"
        } else if code.lowercased().hasPrefix("zh") {
            pack = "zh-CN"
        } else {
            pack = "en"
        }
        let url = Bundle.main.url(forResource: pack, withExtension: "json", subdirectory: "shared/locales")
            ?? Bundle.main.url(forResource: pack, withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let value = obj[key] as? String,
              !value.isEmpty else {
            return fallback
        }
        return value
    }

    private static func boolValue(_ raw: Any?) -> Bool? {
        if let value = raw as? Bool { return value }
        if let value = raw as? NSNumber { return value.boolValue }
        return nil
    }

    private static func int64Value(_ raw: Any?) -> Int64? {
        if let value = raw as? NSNumber { return value.int64Value }
        if let value = raw as? Int64 { return value }
        if let value = raw as? Int { return Int64(value) }
        if let value = raw as? Double { return Int64(value) }
        return nil
    }
}
