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

    var startLabel: String {
        if running { return locale("pause", fallback: "Pause") }
        if paused { return locale("resume", fallback: "Resume") }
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
        } else if paused {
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
            self.applyRemote(message)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            self.applyRemote(applicationContext)
        }
    }

    private func requestSnapshot() {
        guard WCSession.default.activationState == .activated else { return }
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(["cmd": "snapshot"], replyHandler: { payload in
                Task { @MainActor in
                    self.applyRemote(payload)
                }
            }, errorHandler: { _ in })
        }
    }

    private func sendOrLocal(_ cmd: String) {
        if WCSession.isSupported(), WCSession.default.isReachable {
            localOnly = false
            WCSession.default.sendMessage(["cmd": cmd], replyHandler: { payload in
                Task { @MainActor in
                    self.applyRemote(payload)
                }
            }, errorHandler: { _ in
                Task { @MainActor in
                    self.applyLocal(cmd)
                }
            })
            return
        }
        applyLocal(cmd)
    }

    private func applyRemote(_ payload: [String: Any]) {
        localOnly = false
        privacyAccepted = payload["privacyAccepted"] as? Bool ?? privacyAccepted
        if let brand = payload["brandSafe"] as? String, !brand.isEmpty {
            brandSafe = brand
        }
        running = payload["running"] as? Bool ?? false
        paused = payload["paused"] as? Bool ?? false
        if let n = payload["remainMs"] as? NSNumber {
            remainMs = max(0, n.int64Value)
        } else if let n = payload["remainMs"] as? Int64 {
            remainMs = max(0, n)
        }
        if let end = payload["endAt"] as? Double, end > 0 {
            endAt = Date(timeIntervalSince1970: end)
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
}
