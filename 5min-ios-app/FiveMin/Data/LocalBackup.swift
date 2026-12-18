import Foundation

/// On-device JSON backup of prefs, custom scenes, and history.
/// Mirrors web `localBackup.js` — never includes cloud device secrets.
enum LocalBackup {
    static let kind = "5min.chat.backup"
    static let version = 1
    static let maxBackupBytes = 1_000_000
    static let maxHistoryRows = 500

    static func buildBackup(
        prefs: PrefsStore = PrefsStore(),
        history: HistoryStore = .shared
    ) -> [String: Any] {
        var prefPayload: [String: Any] = [
            "locale": prefs.locale,
            "ambient": prefs.ambient.isEmpty ? "off" : prefs.ambient,
            "storageMode": prefs.storageMode,
            "finishTone": prefs.finishTone,
            "finishVibrate": prefs.finishVibrate,
            "finishNotify": prefs.finishNotify,
            "standRitual": P0Features.getStandRitual(),
            "alertProfile": P0Features.getAlertProfile(),
            "overtimeInsight": P0Features.getShowOvertimeInsight(),
            "customMin": prefs.customMin(fallback: 5),
        ]
        for (k, v) in RetentionFeatures.retentionPrefsPayload() {
            prefPayload[k] = v
        }
        prefPayload["customScenes"] = prefs.customScenes().map { scene -> [String: Any] in
            [
                "id": scene.id,
                "name": scene.name,
                "min": scene.min,
            ]
        }
        let historyRows: [[String: Any]] = history.exportForSync().map { row in
            [
                "id": row.clientId,
                "at": row.at,
                "minutes": row.minutes,
                "sceneId": row.sceneId,
                "elapsedMs": row.elapsedMs,
            ]
        }
        let streak = history.streakExport()
        return [
            "kind": kind,
            "v": version,
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "prefs": prefPayload,
            "overtimeStats": P0Features.exportOvertimeStats(),
            "streak": [
                "count": streak.count,
                "lastDay": streak.lastDay,
            ],
            "history": historyRows,
        ]
    }

    static func backupToJson(
        prefs: PrefsStore = PrefsStore(),
        history: HistoryStore = .shared
    ) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: buildBackup(prefs: prefs, history: history), options: [])
        guard let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "LocalBackup", code: 1)
        }
        return text + "\n"
    }

    static func defaultFileName(date: Date = Date()) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return "5min-backup-\(fmt.string(from: date)).json"
    }

    static func parseBackup(_ raw: Any) -> [String: Any]? {
        var data: Any = raw
        if let text = raw as? String {
            var trimmed = text
            if trimmed.hasPrefix("\u{FEFF}") {
                trimmed = String(trimmed.dropFirst())
            }
            trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.utf8.count > maxBackupBytes { return nil }
            guard let bytes = trimmed.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: bytes) else {
                return nil
            }
            data = parsed
        }
        guard var obj = data as? [String: Any] else { return nil }
        guard obj["kind"] as? String == kind else { return nil }
        let v: Int
        if let n = obj["v"] as? Int {
            v = n
        } else if let n = obj["v"] as? NSNumber {
            v = n.intValue
        } else {
            return nil
        }
        if v < 1 || v > version { return nil }
        if obj["deviceSecret"] != nil || obj["deviceId"] != nil || obj["recoveryCode"] != nil {
            return nil
        }
        if let prefs = obj["prefs"] as? [String: Any] {
            if prefs["deviceSecret"] != nil || prefs["deviceId"] != nil {
                return nil
            }
        }
        if var history = obj["history"] as? [[String: Any]], history.count > maxHistoryRows {
            history.sort { a, b in
                let atA = (a["at"] as? NSNumber)?.int64Value ?? (a["at"] as? Int64) ?? 0
                let atB = (b["at"] as? NSNumber)?.int64Value ?? (b["at"] as? Int64) ?? 0
                return atA > atB
            }
            obj["history"] = Array(history.prefix(maxHistoryRows))
        }
        return obj
    }

    /// Applies backup. Does not change `storageMode` or cloud credentials.
    @discardableResult
    static func applyBackup(
        _ snapshot: Any,
        prefs: PrefsStore = PrefsStore(),
        history: HistoryStore = .shared
    ) -> Bool {
        guard let parsed = parseBackup(snapshot) else { return false }
        let remote = parsed["prefs"] as? [String: Any] ?? [:]
        if let locale = remote["locale"] as? String, !locale.isEmpty {
            prefs.locale = locale
        }
        if let ambient = remote["ambient"] as? String, !ambient.isEmpty {
            prefs.ambient = ambient
        }
        if let tone = remote["finishTone"] as? Bool {
            prefs.finishTone = tone
        } else if let tone = remote["finishTone"] as? NSNumber {
            prefs.finishTone = tone.boolValue
        }
        if let vibrate = remote["finishVibrate"] as? Bool {
            prefs.finishVibrate = vibrate
        } else if let vibrate = remote["finishVibrate"] as? NSNumber {
            prefs.finishVibrate = vibrate.boolValue
        }
        if let notify = remote["finishNotify"] as? Bool {
            prefs.finishNotify = notify
        } else if let notify = remote["finishNotify"] as? NSNumber {
            prefs.finishNotify = notify.boolValue
        }
        if let ritual = remote["standRitual"] as? String, ritual == "off" || ritual == "basic" {
            P0Features.setStandRitual(ritual)
        }
        if let profile = remote["alertProfile"] as? String,
           profile == "normal" || profile == "quiet" || profile == "silent" {
            P0Features.setAlertProfile(profile)
        }
        if let insight = remote["overtimeInsight"] as? Bool {
            P0Features.setShowOvertimeInsight(insight)
        } else if let insight = remote["overtimeInsight"] as? NSNumber {
            P0Features.setShowOvertimeInsight(insight.boolValue)
        }
        RetentionFeatures.applyRetentionPrefs(remote)
        if let customMin = remote["customMin"] as? Int {
            prefs.setCustomMin(customMin)
        } else if let customMin = remote["customMin"] as? NSNumber {
            prefs.setCustomMin(customMin.intValue)
        }
        if let scenesArr = remote["customScenes"] as? [[String: Any]] {
            var scenes: [CustomScene] = []
            for o in scenesArr {
                let name = CustomScene.normalizedName((o["name"] as? String) ?? "")
                if name.isEmpty { continue }
                let idRaw = (o["id"] as? String) ?? ""
                let minRaw: Int
                if let m = o["min"] as? Int {
                    minRaw = m
                } else if let m = o["min"] as? NSNumber {
                    minRaw = m.intValue
                } else {
                    minRaw = 5
                }
                scenes.append(CustomScene(
                    id: idRaw.isEmpty ? CustomScene.makeId() : idRaw,
                    name: name,
                    min: CustomScene.clampMinutes(minRaw)
                ))
            }
            prefs.setCustomScenes(scenes)
        }
        if let stats = parsed["overtimeStats"] as? [String: Any] {
            P0Features.importOvertimeStats(stats)
        }
        if let hist = parsed["history"] as? [[String: Any]] {
            var rows: [HistoryStore.SyncSession] = []
            rows.reserveCapacity(min(hist.count, maxHistoryRows))
            for o in hist {
                if rows.count >= maxHistoryRows { break }
                let clientId: String
                if let c = o["clientId"] as? String, !c.isEmpty {
                    clientId = c
                } else if let c = o["id"] as? String, !c.isEmpty {
                    clientId = c
                } else {
                    continue
                }
                let at: Int64
                if let v = o["at"] as? Int64 {
                    at = v
                } else if let v = o["at"] as? Int {
                    at = Int64(v)
                } else if let v = o["at"] as? NSNumber {
                    at = v.int64Value
                } else {
                    continue
                }
                let minutes: Int
                if let v = o["minutes"] as? Int {
                    minutes = v
                } else if let v = o["minutes"] as? NSNumber {
                    minutes = v.intValue
                } else {
                    continue
                }
                if at <= 0 || minutes <= 0 { continue }
                let elapsed: Int64
                if let v = o["elapsedMs"] as? Int64 {
                    elapsed = v
                } else if let v = o["elapsedMs"] as? Int {
                    elapsed = Int64(v)
                } else if let v = o["elapsedMs"] as? NSNumber {
                    elapsed = v.int64Value
                } else {
                    elapsed = 0
                }
                rows.append(HistoryStore.SyncSession(
                    clientId: clientId,
                    at: at,
                    minutes: minutes,
                    sceneId: (o["sceneId"] as? String) ?? "",
                    elapsedMs: elapsed
                ))
            }
            history.replaceAll(rows)
        }
        if let streak = parsed["streak"] as? [String: Any] {
            let count: Int
            if let v = streak["count"] as? Int {
                count = v
            } else if let v = streak["count"] as? NSNumber {
                count = v.intValue
            } else {
                count = 0
            }
            let lastDay: Int64
            if let v = streak["lastDay"] as? Int64 {
                lastDay = v
            } else if let v = streak["lastDay"] as? Int {
                lastDay = Int64(v)
            } else if let v = streak["lastDay"] as? NSNumber {
                lastDay = v.int64Value
            } else {
                lastDay = 0
            }
            history.applyStreakExport(count: count, lastDay: lastDay)
        }
        return true
    }
}
