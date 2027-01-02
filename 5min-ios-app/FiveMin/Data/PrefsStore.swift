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
    private let finishAlarmKitKey = "5min.finish_alarmkit"
    private let storageModeKey = "5min.storage_mode"
    private let deviceIdKey = "5min.device_id"
    private let deviceSecretKey = "5min.device_secret"
    private let sessionRunningKey = "5min.session.running"
    private let sessionEndAtKey = "5min.session.endAt"
    private let sessionTotalMsKey = "5min.session.totalMs"
    private let sessionRemainMsKey = "5min.session.remainMs"
    private let sessionSceneKey = "5min.session.sceneId"
    private let sessionUpdatedAtKey = "5min.session.updatedAt"
    private let overtimeActiveKey = "5min.overtime.active"
    private let overtimeStartKey = "5min.overtime.startAt"
    private let overtimeTotalKey = "5min.overtime.totalMs"
    private let overtimeMsKey = "5min.overtime.ms"
    private let overtimeSceneKey = "5min.overtime.sceneId"
    private let overtimeSessionKey = "5min.overtime.sessionId"
    private let showSceneOnSurfacesKey = "5min.show_scene_on_surfaces"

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

    /// Default false: lock screen, Live Activity, and widgets hide specific scene names.
    var showSceneOnSurfaces: Bool {
        get { defaults.bool(forKey: showSceneOnSurfacesKey) }
        set { defaults.set(newValue, forKey: showSceneOnSurfacesKey) }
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

    /// Optional AlarmKit finish alert. Default off.
    var finishAlarmKit: Bool {
        get { defaults.bool(forKey: finishAlarmKitKey) }
        set { defaults.set(newValue, forKey: finishAlarmKitKey) }
    }

    /// Snapshot of an in-flight countdown so background / kill can reconcile on resume.
    struct RunningSessionSnapshot {
        var endAt: Date?
        var totalMs: Int64
        var remainMs: Int64
        var sceneId: String?
        var running: Bool
        var updatedAt: TimeInterval
    }

    func saveRunningSession(
        running: Bool,
        endAt: Date?,
        totalMs: Int64,
        remainMs: Int64,
        sceneId: String?,
        updatedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        clearOvertimeSession()
        defaults.set(running, forKey: sessionRunningKey)
        defaults.set(NSNumber(value: totalMs), forKey: sessionTotalMsKey)
        defaults.set(NSNumber(value: remainMs), forKey: sessionRemainMsKey)
        defaults.set(updatedAt, forKey: sessionUpdatedAtKey)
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
            running: running,
            updatedAt: defaults.double(forKey: sessionUpdatedAtKey)
        )
    }

    var sessionUpdatedAt: TimeInterval {
        defaults.double(forKey: sessionUpdatedAtKey)
    }

    func markSessionUpdatedAt(_ updatedAt: TimeInterval) {
        defaults.set(updatedAt, forKey: sessionUpdatedAtKey)
    }

    func clearRunningSession() {
        defaults.removeObject(forKey: sessionRunningKey)
        defaults.removeObject(forKey: sessionEndAtKey)
        defaults.removeObject(forKey: sessionTotalMsKey)
        defaults.removeObject(forKey: sessionRemainMsKey)
        defaults.removeObject(forKey: sessionSceneKey)
        defaults.set(Date().timeIntervalSince1970, forKey: sessionUpdatedAtKey)
    }

    /// Snapshot of post-finish overtime so kill / relaunch can resume the overtime clock.
    struct OvertimeSnapshot {
        var startAt: Date
        var totalMs: Int64
        var overtimeMs: Int64
        var sceneId: String?
        var sessionId: Int64
    }

    func saveOvertimeSession(
        startAt: Date,
        totalMs: Int64,
        overtimeMs: Int64,
        sceneId: String?,
        sessionId: Int64
    ) {
        clearRunningSession()
        defaults.set(true, forKey: overtimeActiveKey)
        defaults.set(startAt.timeIntervalSince1970, forKey: overtimeStartKey)
        defaults.set(NSNumber(value: totalMs), forKey: overtimeTotalKey)
        defaults.set(NSNumber(value: max(0, overtimeMs)), forKey: overtimeMsKey)
        defaults.set(NSNumber(value: sessionId), forKey: overtimeSessionKey)
        if let sceneId, !sceneId.isEmpty {
            defaults.set(sceneId, forKey: overtimeSceneKey)
        } else {
            defaults.removeObject(forKey: overtimeSceneKey)
        }
    }

    func loadOvertimeSession() -> OvertimeSnapshot? {
        guard defaults.bool(forKey: overtimeActiveKey) else { return nil }
        guard defaults.object(forKey: overtimeStartKey) != nil else { return nil }
        let startAt = Date(timeIntervalSince1970: defaults.double(forKey: overtimeStartKey))
        let totalMs = (defaults.object(forKey: overtimeTotalKey) as? NSNumber)?.int64Value ?? 0
        guard totalMs > 0 else { return nil }
        let overtimeMs = (defaults.object(forKey: overtimeMsKey) as? NSNumber)?.int64Value ?? 0
        let sessionId = (defaults.object(forKey: overtimeSessionKey) as? NSNumber)?.int64Value ?? 0
        let scene = defaults.string(forKey: overtimeSceneKey)
        return OvertimeSnapshot(
            startAt: startAt,
            totalMs: totalMs,
            overtimeMs: max(0, overtimeMs),
            sceneId: (scene?.isEmpty == false) ? scene : nil,
            sessionId: sessionId
        )
    }

    func clearOvertimeSession() {
        defaults.removeObject(forKey: overtimeActiveKey)
        defaults.removeObject(forKey: overtimeStartKey)
        defaults.removeObject(forKey: overtimeTotalKey)
        defaults.removeObject(forKey: overtimeMsKey)
        defaults.removeObject(forKey: overtimeSceneKey)
        defaults.removeObject(forKey: overtimeSessionKey)
    }

    // MARK: - Light profiles (prefs + custom scenes; never cloud secrets)

    struct LightProfile: Codable, Identifiable, Equatable {
        var id: String
        var name: String
        var snapshot: [String: AnyCodableValue]
    }

    /// Type-erased JSON value for profile snapshots.
    enum AnyCodableValue: Codable, Equatable {
        case string(String)
        case int(Int)
        case bool(Bool)
        case array([[String: AnyCodableValue]])
        case object([String: AnyCodableValue])
        case null

        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if c.decodeNil() { self = .null; return }
            if let v = try? c.decode(Bool.self) { self = .bool(v); return }
            if let v = try? c.decode(Int.self) { self = .int(v); return }
            if let v = try? c.decode(String.self) { self = .string(v); return }
            if let v = try? c.decode([[String: AnyCodableValue]].self) { self = .array(v); return }
            if let v = try? c.decode([String: AnyCodableValue].self) { self = .object(v); return }
            self = .null
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case .string(let v): try c.encode(v)
            case .int(let v): try c.encode(v)
            case .bool(let v): try c.encode(v)
            case .array(let v): try c.encode(v)
            case .object(let v): try c.encode(v)
            case .null: try c.encodeNil()
            }
        }

        var stringValue: String? {
            if case .string(let v) = self { return v }
            return nil
        }

        var intValue: Int? {
            if case .int(let v) = self { return v }
            return nil
        }

        var boolValue: Bool? {
            if case .bool(let v) = self { return v }
            return nil
        }
    }

    static let maxProfiles = 3
    private let profilesKey = "5min.profiles"
    private let activeProfileKey = "5min.profiles_active"

    func listProfiles() -> [LightProfile] {
        guard let data = defaults.data(forKey: profilesKey),
              let list = try? JSONDecoder().decode([LightProfile].self, from: data) else {
            return []
        }
        return Array(list.prefix(Self.maxProfiles))
    }

    func activeProfileId() -> String {
        defaults.string(forKey: activeProfileKey) ?? ""
    }

    private func writeProfiles(_ list: [LightProfile]) {
        if let data = try? JSONEncoder().encode(Array(list.prefix(Self.maxProfiles))) {
            defaults.set(data, forKey: profilesKey)
        }
    }

    private func captureSnapshot() -> [String: AnyCodableValue] {
        var snap: [String: AnyCodableValue] = [
            "locale": .string(locale),
            "ambient": .string(ambient.isEmpty ? "off" : ambient),
            "finishTone": .bool(finishTone),
            "finishVibrate": .bool(finishVibrate),
            "finishNotify": .bool(finishNotify),
            "finishAlarmKit": .bool(finishAlarmKit),
            "customMin": .int(customMin(fallback: 5)),
            "standRitual": .string(P0Features.getStandRitual()),
            "alertProfile": .string(P0Features.getAlertProfile()),
            "overtimeInsight": .bool(P0Features.getShowOvertimeInsight()),
            "nudgeEnabled": .bool(RetentionFeatures.getNudgeEnabled()),
            "nudgeHour": .int(RetentionFeatures.getNudgeHour()),
            "nudgeDays": .string(RetentionFeatures.getNudgeDays()),
            "focusQuietEnabled": .bool(RetentionFeatures.getFocusQuietEnabled()),
            "focusQuietStart": .int(RetentionFeatures.getFocusQuietStart()),
            "focusQuietEnd": .int(RetentionFeatures.getFocusQuietEnd()),
        ]
        let scenes: [[String: AnyCodableValue]] = customScenes().map { s in
            [
                "id": .string(s.id),
                "name": .string(s.name),
                "min": .int(s.min),
            ]
        }
        snap["customScenes"] = .array(scenes)
        return snap
    }

    private func applySnapshot(_ snap: [String: AnyCodableValue]) {
        if let v = snap["locale"]?.stringValue { locale = v }
        if let v = snap["ambient"]?.stringValue { ambient = v }
        if let v = snap["finishTone"]?.boolValue { finishTone = v }
        if let v = snap["finishVibrate"]?.boolValue { finishVibrate = v }
        if let v = snap["finishNotify"]?.boolValue { finishNotify = v }
        if let v = snap["finishAlarmKit"]?.boolValue { finishAlarmKit = v }
        if let v = snap["customMin"]?.intValue { setCustomMin(v) }
        if let v = snap["standRitual"]?.stringValue { P0Features.setStandRitual(v) }
        if let v = snap["alertProfile"]?.stringValue { P0Features.setAlertProfile(v) }
        if let v = snap["overtimeInsight"]?.boolValue { P0Features.setShowOvertimeInsight(v) }
        if let v = snap["nudgeEnabled"]?.boolValue { RetentionFeatures.setNudgeEnabled(v) }
        if let v = snap["nudgeHour"]?.intValue { RetentionFeatures.setNudgeHour(v) }
        if let v = snap["nudgeDays"]?.stringValue { RetentionFeatures.setNudgeDays(v) }
        if let v = snap["focusQuietEnabled"]?.boolValue { RetentionFeatures.setFocusQuietEnabled(v) }
        if let v = snap["focusQuietStart"]?.intValue { RetentionFeatures.setFocusQuietStart(v) }
        if let v = snap["focusQuietEnd"]?.intValue { RetentionFeatures.setFocusQuietEnd(v) }
        if case .array(let rows) = snap["customScenes"] {
            let scenes: [CustomScene] = rows.compactMap { row in
                guard let name = row["name"]?.stringValue, !name.isEmpty else { return nil }
                let id = row["id"]?.stringValue ?? CustomScene.makeId()
                let min = row["min"]?.intValue ?? 5
                return CustomScene(id: id, name: CustomScene.normalizedName(name), min: CustomScene.clampMinutes(min))
            }
            setCustomScenes(scenes)
        }
    }

    func saveActiveProfileSnapshot() {
        let id = activeProfileId()
        guard !id.isEmpty else { return }
        var list = listProfiles()
        guard let idx = list.firstIndex(where: { $0.id == id }) else { return }
        list[idx].snapshot = captureSnapshot()
        writeProfiles(list)
    }

    @discardableResult
    func addProfile(name: String) -> LightProfile? {
        var list = listProfiles()
        if list.count >= Self.maxProfiles { return nil }
        let cleaned = CustomScene.normalizedName(name)
        guard !cleaned.isEmpty else { return nil }
        saveActiveProfileSnapshot()
        let profile = LightProfile(
            id: "profile_\(UUID().uuidString.lowercased())",
            name: cleaned,
            snapshot: captureSnapshot()
        )
        list.append(profile)
        writeProfiles(list)
        defaults.set(profile.id, forKey: activeProfileKey)
        return profile
    }

    @discardableResult
    func switchProfile(id: String) -> Bool {
        let list = listProfiles()
        guard let target = list.first(where: { $0.id == id }) else { return false }
        saveActiveProfileSnapshot()
        applySnapshot(target.snapshot)
        defaults.set(id, forKey: activeProfileKey)
        return true
    }
}
