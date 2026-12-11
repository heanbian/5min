import Foundation

struct CustomScene: Codable, Identifiable, Equatable, Hashable {
    let id: String
    var name: String
    var min: Int

    static let groupId = "custom"
    static let idPrefix = "custom_"
    static let maxCount = 30
    static let maxNameLength = 24

    static func makeId() -> String {
        "\(idPrefix)\(UUID().uuidString.lowercased())"
    }

    static func clampMinutes(_ value: Int) -> Int {
        Swift.max(1, Swift.min(90, value))
    }

    static func normalizedName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count <= maxNameLength { return trimmed }
        let end = trimmed.index(trimmed.startIndex, offsetBy: maxNameLength)
        return String(trimmed[..<end])
    }
}

/// App settings only; session history lives in HistoryStore (SQLite).
final class PrefsStore {
    private let defaults = UserDefaults.standard
    private let localeKey = "5min.locale"
    private let ambientKey = "5min.ambient"
    private let customMinKey = "5min.custom_min"
    private let customScenesKey = "5min.custom_scenes"
    private let customScenesMigratedKey = "5min.custom_scenes_migrated"
    private let privacyKey = "5min.privacy_accepted"
    private let finishToneKey = "5min.finish_tone"
    private let finishVibrateKey = "5min.finish_vibrate"
    private let finishNotifyKey = "5min.finish_notify"
    private let storageModeKey = "5min.storage_mode"
    private let deviceIdKey = "5min.device_id"
    private let deviceSecretKey = "5min.device_secret"
    private let sessionRunningKey = "5min.session.running"
    private let sessionEndAtKey = "5min.session.endAt"
    private let sessionTotalMsKey = "5min.session.totalMs"
    private let sessionRemainMsKey = "5min.session.remainMs"
    private let sessionSceneKey = "5min.session.sceneId"

    static let modeLocal = "local"
    static let modeCloud = "cloud"

    init() {
        migrateDeviceCredentialsToKeychainIfNeeded()
    }

    var locale: String {
        get { defaults.string(forKey: localeKey) ?? "" }
        set { defaults.set(newValue, forKey: localeKey) }
    }

    var ambient: String {
        get { defaults.string(forKey: ambientKey) ?? "off" }
        set { defaults.set(newValue, forKey: ambientKey) }
    }

    var privacyAccepted: Bool {
        get { defaults.bool(forKey: privacyKey) }
        set { defaults.set(newValue, forKey: privacyKey) }
    }

    var storageMode: String {
        get {
            defaults.string(forKey: storageModeKey) == Self.modeCloud ? Self.modeCloud : Self.modeLocal
        }
        set {
            defaults.set(newValue == Self.modeCloud ? Self.modeCloud : Self.modeLocal, forKey: storageModeKey)
        }
    }

    var deviceId: String {
        get {
            if let secure = KeychainStore.string(forKey: deviceIdKey), !secure.isEmpty {
                return secure
            }
            return defaults.string(forKey: deviceIdKey) ?? ""
        }
        set {
            KeychainStore.setString(newValue, forKey: deviceIdKey)
            defaults.removeObject(forKey: deviceIdKey)
        }
    }

    var deviceSecret: String {
        get {
            if let secure = KeychainStore.string(forKey: deviceSecretKey), !secure.isEmpty {
                return secure
            }
            return defaults.string(forKey: deviceSecretKey) ?? ""
        }
        set {
            KeychainStore.setString(newValue, forKey: deviceSecretKey)
            defaults.removeObject(forKey: deviceSecretKey)
        }
    }

    func setDeviceCredentials(id: String, secret: String) {
        KeychainStore.setString(id, forKey: deviceIdKey)
        KeychainStore.setString(secret, forKey: deviceSecretKey)
        // Drop plaintext UserDefaults copies from older builds.
        defaults.removeObject(forKey: deviceIdKey)
        defaults.removeObject(forKey: deviceSecretKey)
    }

    /// Drop cloud identity when leaving cloud mode.
    func clearDeviceCredentials() {
        KeychainStore.delete(forKey: deviceIdKey)
        KeychainStore.delete(forKey: deviceSecretKey)
        defaults.removeObject(forKey: deviceIdKey)
        defaults.removeObject(forKey: deviceSecretKey)
    }

    /// Recovery code: deviceId:deviceSecret
    func formatRecoveryCode() -> String {
        let id = deviceId
        let secret = deviceSecret
        if id.isEmpty || secret.isEmpty { return "" }
        return "\(id):\(secret)"
    }

    func parseRecoveryCode(_ raw: String) -> (deviceId: String, deviceSecret: String)? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let idx = text.firstIndex(of: ":") else { return nil }
        let id = String(text[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = String(text[text.index(after: idx)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        if id.isEmpty || secret.count < 32 { return nil }
        let idOk = id.range(of: #"^[0-9a-fA-F-]{36}$"#, options: .regularExpression) != nil
        let secretOk = secret.range(of: #"^[0-9a-fA-F]+$"#, options: .regularExpression) != nil
        guard idOk, secretOk else { return nil }
        return (id, secret)
    }

    /// One-shot: move legacy UserDefaults credentials into Keychain.
    func migrateDeviceCredentialsToKeychainIfNeeded() {
        let legacyId = defaults.string(forKey: deviceIdKey) ?? ""
        let legacySecret = defaults.string(forKey: deviceSecretKey) ?? ""
        let hasSecure =
            !(KeychainStore.string(forKey: deviceIdKey) ?? "").isEmpty ||
            !(KeychainStore.string(forKey: deviceSecretKey) ?? "").isEmpty
        if hasSecure {
            if !legacyId.isEmpty || !legacySecret.isEmpty {
                defaults.removeObject(forKey: deviceIdKey)
                defaults.removeObject(forKey: deviceSecretKey)
            }
            return
        }
        guard !legacyId.isEmpty || !legacySecret.isEmpty else { return }
        if !legacyId.isEmpty { KeychainStore.setString(legacyId, forKey: deviceIdKey) }
        if !legacySecret.isEmpty { KeychainStore.setString(legacySecret, forKey: deviceSecretKey) }
        defaults.removeObject(forKey: deviceIdKey)
        defaults.removeObject(forKey: deviceSecretKey)
    }

    func customMin(fallback: Int = 5) -> Int {
        let n = defaults.object(forKey: customMinKey) as? Int ?? fallback
        if n < 1 { return fallback }
        return Swift.min(90, n)
    }

    func setCustomMin(_ value: Int) {
        defaults.set(CustomScene.clampMinutes(value), forKey: customMinKey)
    }

    func customScenes() -> [CustomScene] {
        guard let data = defaults.data(forKey: customScenesKey),
              let list = try? JSONDecoder().decode([CustomScene].self, from: data) else {
            return []
        }
        return list
            .map { scene in
                CustomScene(
                    id: scene.id.isEmpty ? CustomScene.makeId() : scene.id,
                    name: CustomScene.normalizedName(scene.name),
                    min: CustomScene.clampMinutes(scene.min)
                )
            }
            .filter { !$0.name.isEmpty }
            .prefix(CustomScene.maxCount)
            .map { $0 }
    }

    func setCustomScenes(_ scenes: [CustomScene]) {
        let cleaned = scenes
            .map { scene in
                CustomScene(
                    id: scene.id.isEmpty ? CustomScene.makeId() : scene.id,
                    name: CustomScene.normalizedName(scene.name),
                    min: CustomScene.clampMinutes(scene.min)
                )
            }
            .filter { !$0.name.isEmpty }
            .prefix(CustomScene.maxCount)
            .map { $0 }
        if let data = try? JSONEncoder().encode(Array(cleaned)) {
            defaults.set(data, forKey: customScenesKey)
        }
        markCustomScenesMigrated()
    }

    var customScenesMigrated: Bool {
        defaults.bool(forKey: customScenesMigratedKey)
    }

    func markCustomScenesMigrated() {
        defaults.set(true, forKey: customScenesMigratedKey)
    }

    var finishTone: Bool {
        get {
            if let value = defaults.object(forKey: finishToneKey) as? Bool {
                return value
            }
            return ambient != "off"
        }
        set { defaults.set(newValue, forKey: finishToneKey) }
    }

    var finishVibrate: Bool {
        get {
            if defaults.object(forKey: finishVibrateKey) == nil { return true }
            return defaults.bool(forKey: finishVibrateKey)
        }
        set { defaults.set(newValue, forKey: finishVibrateKey) }
    }

    var finishNotify: Bool {
        get {
            if defaults.object(forKey: finishNotifyKey) == nil { return true }
            return defaults.bool(forKey: finishNotifyKey)
        }
        set { defaults.set(newValue, forKey: finishNotifyKey) }
    }

    /// Snapshot of an in-flight countdown so background / kill can reconcile on resume.
    struct RunningSessionSnapshot {
        var endAt: Date?
        var totalMs: Int64
        var remainMs: Int64
        var sceneId: String?
        var running: Bool
    }

    func saveRunningSession(
        running: Bool,
        endAt: Date?,
        totalMs: Int64,
        remainMs: Int64,
        sceneId: String?
    ) {
        defaults.set(running, forKey: sessionRunningKey)
        defaults.set(NSNumber(value: totalMs), forKey: sessionTotalMsKey)
        defaults.set(NSNumber(value: remainMs), forKey: sessionRemainMsKey)
        if let sceneId, !sceneId.isEmpty {
            defaults.set(sceneId, forKey: sessionSceneKey)
        } else {
            defaults.removeObject(forKey: sessionSceneKey)
        }
        if let endAt {
            defaults.set(endAt.timeIntervalSince1970, forKey: sessionEndAtKey)
        } else {
            defaults.removeObject(forKey: sessionEndAtKey)
        }
    }

    func loadRunningSession() -> RunningSessionSnapshot? {
        guard defaults.object(forKey: sessionRunningKey) != nil else { return nil }
        let running = defaults.bool(forKey: sessionRunningKey)
        let totalMs = (defaults.object(forKey: sessionTotalMsKey) as? NSNumber)?.int64Value ?? 0
        let remainMs = (defaults.object(forKey: sessionRemainMsKey) as? NSNumber)?.int64Value ?? 0
        guard totalMs > 0 else { return nil }
        let endAt: Date? = {
            guard defaults.object(forKey: sessionEndAtKey) != nil else { return nil }
            return Date(timeIntervalSince1970: defaults.double(forKey: sessionEndAtKey))
        }()
        let scene = defaults.string(forKey: sessionSceneKey)
        return RunningSessionSnapshot(
            endAt: endAt,
            totalMs: totalMs,
            remainMs: max(0, remainMs),
            sceneId: (scene?.isEmpty == false) ? scene : nil,
            running: running
        )
    }

    func clearRunningSession() {
        defaults.removeObject(forKey: sessionRunningKey)
        defaults.removeObject(forKey: sessionEndAtKey)
        defaults.removeObject(forKey: sessionTotalMsKey)
        defaults.removeObject(forKey: sessionRemainMsKey)
        defaults.removeObject(forKey: sessionSceneKey)
    }
}
