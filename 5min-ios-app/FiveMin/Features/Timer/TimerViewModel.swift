import Foundation
import SwiftUI
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif

enum TimerPhase {
    case idle, running, paused, warn, done
}

@MainActor
@Observable
final class TimerViewModel {
    let catalog = SharedCatalog()
    private let prefs = PrefsStore()
    private let history = HistoryStore.shared
    @ObservationIgnored
    private let cloud: CloudSync

    init() {
        cloud = CloudSync(prefs: prefs, history: history)
        cloud.onBackgroundFailure = { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.storageSyncStatus = self.t("storageSyncFail")
            }
        }
    }

    var locale: String = "zh-CN"
    var totalMs: Int64 = 5 * 60 * 1000
    var remainMs: Int64 = 5 * 60 * 1000
    var running = false
    var finished = false
    var activeSceneId: String?
    var ambient: String = "off"
    var statsCount = 0
    var statsMs: Int64 = 0
    var phase: TimerPhase = .idle
    var privacyAccepted = false
    var customMin = 5
    var customScenes: [CustomScene] = []
    var suggestedSceneIds: [String] = []
    var recordsEpoch = 0
    var pendingSceneId: String?
    /// 0 records · 1 home · 2 mine
    var selectedTab = 1
    var finishTone = true
    var finishVibrate = true
    var finishNotify = true
    var finishAlarmKit = false
    /// Set when turning on 到点强提醒 fails because AlarmKit is not authorized.
    var finishAlarmPermissionDenied = false
    var showSceneOnSurfaces = false
    var inOvertime = false
    var overtimeMs: Int64 = 0
    var storageMode = PrefsStore.modeLocal
    var storageSyncStatus = ""
    var standRitual = P0Features.ritualBasic
    var alertProfile = P0Features.profileNormal
    var showRitual = false
    var ritualUp = false
    var ritualStretch = false
    var ritualLeave = false
    var nudgeEnabled = false
    var nudgeHour = 9
    var nudgeDays = RetentionFeatures.nudgeDaysEveryday
    var focusQuietEnabled = false
    var focusQuietStart = 22
    var focusQuietEnd = 7
    var profiles: [PrefsStore.LightProfile] = []
    var activeProfileId = ""
    var scenePackToast = ""
    /// Soft home banner: enabled nudge + no session yet today.
    var showInAppNudge = false
    /// Soft recover cue under today stats (cached — avoid SQLite in TimerView body).
    var canRecoverStreak = false
    /// Milestone toast after recording a session (nil = hidden).
    var milestoneToastN: Int?

    private var endAt: Date?
    private var overtimeStart: Date?
    private var tickTask: Task<Void, Never>?
    private var finishedHandled = false
    private var lastRecordedSessionId: Int64?
    /// Defer ritual sheet until milestone alert is dismissed (one primary modal).
    private var pendingRitual = false
    /// When true, `consumePendingScene` also starts the timer (widget / App Intent / deep link).
    private var pendingAutoStart = false
    /// Frozen at finish for Live Activity overtime ticks (avoid SQLite every second).
    private var overtimeLAStreak: Int?
    private var overtimeLARitualHint: String?
    /// Avoid double-counting weekly overtime insight across background commits.
    private var overtimeInsightRecorded = false
    /// Last elapsed written during overtime (skip no-op SQLite updates).
    private var lastCommittedElapsedMs: Int64 = 0
    @ObservationIgnored
    private var surfaceObserver: NSObjectProtocol?
    @ObservationIgnored
    private var applyingSurface = false

    var suggestedGroup: SceneGroupDTO {
        SceneGroupDTO(id: SceneRanker.groupId, labelKey: SceneRanker.labelKey, doneKey: nil)
    }

    var customGroup: SceneGroupDTO {
        SceneGroupDTO(id: CustomScene.groupId, labelKey: "sceneGroupCustom", doneKey: nil)
    }

    private var pickerCacheKey: String = ""
    private var cachedPickerGroups: [SceneGroupDTO] = []
    private var cachedScenesByGroup: [String: [SceneDTO]] = [:]

    private func invalidatePickerCache() {
        pickerCacheKey = ""
    }

    private func ensurePickerCache() {
        let key =
            "\(locale)|\(suggestedSceneIds.joined(separator: ","))|" +
            customScenes.map { "\($0.id):\($0.min)" }.joined(separator: ";")
        if key == pickerCacheKey { return }
        let profile = LocaleSceneProfiles.resolve(locale: locale)
        var byGroup: [String: [SceneDTO]] = [:]
        let suggested = suggestedSceneIds.compactMap { sceneDTO(for: $0) }
        if !suggested.isEmpty { byGroup[SceneRanker.groupId] = suggested }
        let custom = customScenes.map { custom in
            SceneDTO(
                id: custom.id,
                min: custom.min,
                group: CustomScene.groupId,
                labelKey: custom.id,
                titleKey: custom.id,
                doneKey: nil
            )
        }
        if !custom.isEmpty { byGroup[CustomScene.groupId] = custom }
        for group in LocaleSceneProfiles.orderGroups(catalog.groups, profile: profile) {
            let items = catalog.scenes.filter {
                $0.group == group.id && !LocaleSceneProfiles.isSceneHidden($0.id, profile: profile)
            }
            if !items.isEmpty { byGroup[group.id] = items }
        }
        var groups: [SceneGroupDTO] = []
        if byGroup[SceneRanker.groupId] != nil { groups.append(suggestedGroup) }
        if byGroup[CustomScene.groupId] != nil { groups.append(customGroup) }
        for group in LocaleSceneProfiles.orderGroups(catalog.groups, profile: profile)
        where byGroup[group.id] != nil {
            groups.append(group)
        }
        cachedScenesByGroup = byGroup
        cachedPickerGroups = groups
        pickerCacheKey = key
    }

    var pickerGroups: [SceneGroupDTO] {
        ensurePickerCache()
        return cachedPickerGroups
    }

    var chipSceneIds: [String] {
        Array(suggestedSceneIds.prefix(SceneRanker.chipN))
    }

    var progress: CGFloat {
        guard totalMs > 0 else { return 0 }
        return CGFloat(remainMs) / CGFloat(totalMs)
    }

    var alertSoundOn: Bool { resolvedFinishAlerts().withTone }

    private func resolvedFinishAlerts() -> P0Features.FinishAlerts {
        var alerts = P0Features.resolveFinishAlerts(
            finishTone: finishTone,
            finishVibrate: finishVibrate,
            finishNotify: finishNotify
        )
        if RetentionFeatures.isInFocusQuietHours() || WidgetShared.focusVibrateOnly {
            alerts.withTone = false
            if finishVibrate { alerts.withVibrate = true }
        }
        return alerts
    }

    var appLocaleCodes: [String] {
        AppLocales.filter(catalog.localeCodes)
    }

    func bootstrap() {
        NotificationService.configure()
        privacyAccepted = prefs.privacyAccepted
        let saved = prefs.locale
        locale = I18n.resolve(
            catalog: catalog,
            saved: saved,
            preferredLanguages: Locale.preferredLanguages
        )
        if saved != locale { prefs.locale = locale }
        ambient = prefs.ambient
        finishTone = prefs.finishTone
        finishVibrate = prefs.finishVibrate
        finishNotify = prefs.finishNotify
        finishAlarmKit = prefs.finishAlarmKit
        refreshFinishAlarmAuthorization()
        showSceneOnSurfaces = prefs.showSceneOnSurfaces
        standRitual = P0Features.getStandRitual()
        alertProfile = P0Features.getAlertProfile()
        nudgeEnabled = RetentionFeatures.getNudgeEnabled()
        nudgeHour = RetentionFeatures.getNudgeHour()
        nudgeDays = RetentionFeatures.getNudgeDays()
        focusQuietEnabled = RetentionFeatures.getFocusQuietEnabled()
        focusQuietStart = RetentionFeatures.getFocusQuietStart()
        focusQuietEnd = RetentionFeatures.getFocusQuietEnd()
        profiles = prefs.listProfiles()
        activeProfileId = prefs.activeProfileId()
        storageMode = prefs.storageMode
        customMin = prefs.customMin(fallback: catalog.defaultMin)
        customScenes = prefs.customScenes()
        migrateLegacyCustomMinIfNeeded()
        if let toilet = catalog.scenes.first(where: { $0.id == "toilet" }),
           customMin == toilet.min {
            setPreset(minutes: toilet.min, sceneId: toilet.id)
        } else if let match = customScenes.first(where: { $0.min == customMin }) {
            setPreset(minutes: match.min, sceneId: match.id)
        } else {
            setPreset(minutes: customMin, sceneId: nil)
        }
        refreshTodayStats()
        refreshSuggested()
        refreshPhase()
        refreshInAppNudge()
        if privacyAccepted {
            consumeShortcutPending()
        }
        // Store-screenshot launches must stay free of the system notification prompt.
        if privacyAccepted, !Self.isStoreScreenshotLaunch {
            Task {
                await NotificationService.requestPermission()
                refreshDailyNudgeSchedule()
            }
        } else {
            refreshDailyNudgeSchedule()
        }
        scheduleCloudSyncIfNeeded()
        WidgetShared.setLocale(locale)
        publishSurfacePrefs()
        observeSurfaceChanges()
        restorePersistedSessionIfNeeded()
        restorePersistedOvertimeIfNeeded()
        LiveActivityController.shared.setAppActive(true)
        reconcileTimerAfterForeground()
        applyStoreScreenshotSceneIfNeeded()
        if ambient != "off" {
            AmbientPlayer.shared.setMode(ambient)
        }
    }

    /// Persist countdown / overtime and flush pending cloud pushes when leaving the foreground.
    func persistForBackground() {
        LiveActivityController.shared.setAppActive(false)
        if running {
            persistRunningSession()
        }
        if inOvertime {
            persistOvertimeSession()
            // Snapshot + idempotent elapsed only — no insight / recordsEpoch side effects.
            syncOvertimeElapsedToHistory(pushAndRefresh: false)
            // One last LA push so lock screen isn't stuck on a stale second.
            LiveActivityController.shared.updateOvertime(
                overtimeMs: overtimeMs,
                sceneTitle: notifySceneName(),
                todayCount: statsCount,
                streakDays: overtimeLAStreak,
                ritualHint: overtimeLARitualHint,
                force: true
            )
        }
        cloud.flushPushPrefs()
        cloud.flushPushSessions()
    }

    /// Call when returning to foreground — catches finish while suspended / after relaunch.
    func reconcileTimerAfterForeground() {
        LiveActivityController.shared.setAppActive(true)
        refreshFinishAlarmAuthorization()
        applySurfaceSessionIfNeeded()
        if running, let endAt {
            let remain = max(0, Int64(endAt.timeIntervalSinceNow * 1000))
            if remain <= 0 {
                remainMs = 0
                // Expired while suspended/killed — still give in-app finish feedback.
                handleFinish(fromTicker: false)
            } else {
                remainMs = remain
                persistRunningSession()
                if tickTask == nil { startTicker() }
                refreshPhase()
                // Recreate Live Activity after process death (update alone needs an existing activity).
                LiveActivityController.shared.ensureRunning(
                    sceneId: activeSceneId ?? "toilet",
                    sceneTitle: notifySceneName(),
                    endAt: endAt,
                    remainMs: remainMs
                )
            }
            return
        }
        if inOvertime {
            if tickTask == nil { startTicker() }
            refreshPhase()
            return
        }
        if !running, remainMs > 0, remainMs <= totalMs, !finished {
            refreshPhase()
        }
    }

    /// Deep link / App Intent / widget pending scene (Android ShortcutPending).
    func consumeShortcutPending() {
        guard privacyAccepted else { return }
        guard let pending = ShortcutPending.take() else { return }
        pendingSceneId = pending.scene
        pendingAutoStart = pending.autoStart
        selectedTab = 1
        consumePendingScene()
    }

    func handleDeepLink(_ url: URL) {
        ShortcutPending.offer(url: url)
        consumeShortcutPending()
    }

    func scheduleCloudSyncIfNeeded() {
        Task {
            guard prefs.storageMode == PrefsStore.modeCloud else { return }
            let ok = await cloud.scheduleSync()
            if ok {
                reloadPrefsFromStore()
                recordsEpoch += 1
                refreshTodayStats()
                refreshSuggested()
                if storageSyncStatus == t("storageSyncFail") || storageSyncStatus == t("storageSyncing") {
                    storageSyncStatus = t("storageSyncOk")
                }
            } else {
                storageSyncStatus = t("storageSyncFail")
            }
        }
    }

    func refreshSuggested() {
        let known = Set(catalog.scenes.map(\.id) + customScenes.map(\.id))
        let sessions = history.getHistory().map {
            SceneRanker.SessionRef(sceneId: $0.sceneId, at: $0.at)
        }
        let profile = LocaleSceneProfiles.resolve(locale: locale)
        let ranked = SceneRanker.rank(sessions: sessions, knownIds: known)
        suggestedSceneIds = LocaleSceneProfiles.mergePinnedSuggested(
            ranked: ranked,
            pin: profile.pin,
            knownIds: known,
            hideScenes: Set(profile.hideScenes)
        )
        .filter { sceneDTO(for: $0) != nil }
        invalidatePickerCache()
    }

    private static var isStoreScreenshotLaunch: Bool {
        ProcessInfo.processInfo.environment["FIVEMIN_SCREENSHOT"] != nil
    }

    /// DEBUG-only: drive UI for `scripts/capture_store_screenshots.sh` via `FIVEMIN_SCREENSHOT`.
    /// In-memory only — no privacy persist / no durable history write for done.
    private func applyStoreScreenshotSceneIfNeeded() {
#if DEBUG
        guard let scene = ProcessInfo.processInfo.environment["FIVEMIN_SCREENSHOT"] else { return }
        // In-memory only — do not persist privacyAccepted from launch env.
        privacyAccepted = true
        switch scene {
        case "home", "idle":
            selectedTab = 1
            if running || finished || remainMs != totalMs {
                reset()
            }
            setPreset(minutes: 5, sceneId: "toilet")
        case "running":
            selectedTab = 1
            setPreset(minutes: 5, sceneId: "toilet")
            // Defer so the first frame paints before the countdown starts.
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(400))
                guard let self else { return }
                self.remainMs = 3 * 60_000 + 42_000
                self.start()
            }
        case "warn":
            selectedTab = 1
            setPreset(minutes: 5, sceneId: "toilet")
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(400))
                guard let self else { return }
                self.remainMs = 42_000
                self.start()
            }
        case "done":
            selectedTab = 1
            setPreset(minutes: 5, sceneId: "toilet")
            // Finished UI without sound / notification / history write (store marketing shot).
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                guard let self else { return }
                self.finishedHandled = true
                self.stopTicker()
                NotificationService.cancelFinish()
                FinishAlarmService.cancel()
                self.running = false
                self.finished = true
                self.remainMs = 0
                self.inOvertime = true
                self.overtimeStart = Date().addingTimeInterval(-12)
                self.overtimeMs = 12_000
                // Fake id only — never write marketing scenes into durable history.
                self.lastRecordedSessionId = -1
                self.statsCount = max(1, self.statsCount)
                self.statsMs = max(self.totalMs, self.statsMs)
                self.refreshPhase()
                self.startTicker()
            }
        case "records":
            seedStoreScreenshotHistory()
            refreshTodayStats()
            selectedTab = 0
            recordsEpoch += 1
        case "mine":
            selectedTab = 2
        default:
            break
        }
#endif
    }

#if DEBUG
    private func seedStoreScreenshotHistory() {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let samples: [(offsetMs: Int64, minutes: Int, scene: String)] = [
            (30 * 60_000, 5, "toilet"),
            (3 * 60 * 60_000, 3, "brush"),
            (26 * 60 * 60_000, 5, "tea"),
            (50 * 60 * 60_000, 10, "coffee"),
        ]
        for sample in samples {
            history.insertDemoSession(
                at: now - sample.offsetMs,
                minutes: sample.minutes,
                sceneId: sample.scene
            )
        }
        refreshSuggested()
    }
#endif

    func t(_ key: String, _ vars: [String: String] = [:]) -> String {
        catalog.t(locale, key, vars)
    }

    func acceptPrivacy() {
        privacyAccepted = true
        prefs.privacyAccepted = true
        WidgetShared.privacyAccepted = true
        consumeShortcutPending()
        Task {
            await NotificationService.requestPermission()
            refreshDailyNudgeSchedule()
        }
    }

    func setLocale(_ code: String) {
        let value = AppLocales.normalize(
            I18n.resolve(catalog: catalog, saved: code, preferredLanguages: [code])
        )
        locale = value
        prefs.locale = value
        WidgetShared.setLocale(value)
        NotificationService.registerFinishCategory()
        PlatformCapabilities.reloadHomeWidget()
        invalidatePickerCache()
        refreshSuggested()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func setAmbient(_ mode: String) {
        let next = AmbientPlayer.modes.contains(mode) ? mode : "off"
        ambient = next
        prefs.ambient = next
        AmbientPlayer.shared.setMode(next)
        cloud.schedulePushPrefs()
    }

    /// Cycle off → rain → waves → clock → off (home speaker control).
    func cycleAmbient() {
        let modes = AmbientPlayer.modes
        let idx = modes.firstIndex(of: ambient) ?? 0
        setAmbient(modes[(idx + 1) % modes.count])
    }

    func setFinishTone(_ on: Bool) {
        finishTone = on
        prefs.finishTone = on
        WidgetShared.finishTone = on
        cloud.schedulePushPrefs()
    }

    func setFinishVibrate(_ on: Bool) {
        finishVibrate = on
        prefs.finishVibrate = on
        cloud.schedulePushPrefs()
    }

    func setFinishNotify(_ on: Bool) {
        finishNotify = on
        prefs.finishNotify = on
        WidgetShared.finishNotify = on
        cloud.schedulePushPrefs()
    }

    func setFinishAlarmKit(_ on: Bool) {
        Task { @MainActor in
            if on {
                let allowed = await FinishAlarmService.requestAuthorization()
                guard allowed else {
                    finishAlarmKit = false
                    prefs.finishAlarmKit = false
                    WidgetShared.finishAlarmKit = false
                    finishAlarmPermissionDenied = true
                    return
                }
                finishAlarmPermissionDenied = false
            } else {
                FinishAlarmService.cancel()
                finishAlarmPermissionDenied = false
            }
            finishAlarmKit = on
            prefs.finishAlarmKit = on
            WidgetShared.finishAlarmKit = on
            if on, running {
                FinishAlarmService.syncWithCurrentSession()
            }
            cloud.schedulePushPrefs()
        }
    }

    /// Alarm permission can change in Settings while the app is away.
    func refreshFinishAlarmAuthorization() {
        guard FinishAlarmService.isSupported, finishAlarmKit else { return }
        guard !FinishAlarmService.isAuthorized else { return }
        finishAlarmKit = false
        prefs.finishAlarmKit = false
        WidgetShared.finishAlarmKit = false
        FinishAlarmService.cancel()
        if running, let endAt, resolvedFinishAlerts().withNotify {
            let vars = notifyVars()
            NotificationService.scheduleFinish(
                at: endAt,
                title: t("notifyTitle", vars),
                body: notifyBodyText(vars),
                withSound: resolvedFinishAlerts().withTone,
                sceneId: activeSceneId
            )
        }
        cloud.schedulePushPrefs()
    }

    func setShowSceneOnSurfaces(_ on: Bool) {
        showSceneOnSurfaces = on
        prefs.showSceneOnSurfaces = on
        WidgetShared.showSceneNames = on
        PlatformCapabilities.reloadAllWidgets()
        if running || (!finished && remainMs > 0 && remainMs <= totalMs) {
            LiveActivityController.shared.update(
                endAt: endAt ?? Date().addingTimeInterval(Double(remainMs) / 1000.0),
                remainMs: remainMs,
                running: running,
                sceneTitle: notifySceneName()
            )
        }
        cloud.schedulePushPrefs()
    }

    func setShowOvertimeInsight(_ on: Bool) {
        P0Features.setShowOvertimeInsight(on)
        recordsEpoch += 1
        cloud.schedulePushPrefs()
    }

    func setStandRitual(_ mode: String) {
        P0Features.setStandRitual(mode)
        standRitual = P0Features.getStandRitual()
        cloud.schedulePushPrefs()
    }

    func setAlertProfile(_ mode: String) {
        P0Features.setAlertProfile(mode)
        alertProfile = P0Features.getAlertProfile()
        cloud.schedulePushPrefs()
    }

    func setNudgeEnabled(_ on: Bool) {
        RetentionFeatures.setNudgeEnabled(on)
        nudgeEnabled = RetentionFeatures.getNudgeEnabled()
        refreshInAppNudge()
        Task {
            if on { await NotificationService.ensureAuthorized() }
            refreshDailyNudgeSchedule()
        }
        cloud.schedulePushPrefs()
    }

    func setNudgeHour(_ hour: Int) {
        nudgeHour = RetentionFeatures.setNudgeHour(hour)
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func setNudgeDays(_ mode: String) {
        nudgeDays = RetentionFeatures.setNudgeDays(mode)
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func setFocusQuietEnabled(_ on: Bool) {
        RetentionFeatures.setFocusQuietEnabled(on)
        focusQuietEnabled = RetentionFeatures.getFocusQuietEnabled()
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func setFocusQuietStart(_ hour: Int) {
        focusQuietStart = RetentionFeatures.setFocusQuietStart(hour)
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func setFocusQuietEnd(_ hour: Int) {
        focusQuietEnd = RetentionFeatures.setFocusQuietEnd(hour)
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func applyScenePack(_ packId: String) {
        let added = ScenePacks.apply(
            packId: packId,
            prefs: prefs,
            catalog: catalog,
            localize: { t($0) }
        )
        customScenes = prefs.customScenes()
        if added > 0 {
            scenePackToast = t("scenePackApplied")
            cloud.schedulePushPrefs()
        }
    }

    func addLightProfile(name: String) {
        guard prefs.addProfile(name: name) != nil else { return }
        profiles = prefs.listProfiles()
        activeProfileId = prefs.activeProfileId()
        reloadFromPrefsAfterProfileSwitch()
    }

    func switchLightProfile(id: String) {
        guard prefs.switchProfile(id: id) else { return }
        profiles = prefs.listProfiles()
        activeProfileId = prefs.activeProfileId()
        reloadFromPrefsAfterProfileSwitch()
    }

    private func reloadFromPrefsAfterProfileSwitch() {
        locale = I18n.resolve(catalog: catalog, saved: prefs.locale, preferredLanguages: Locale.preferredLanguages)
        WidgetShared.setLocale(locale)
        PlatformCapabilities.reloadHomeWidget()
        ambient = prefs.ambient
        AmbientPlayer.shared.setMode(ambient)
        finishTone = prefs.finishTone
        finishVibrate = prefs.finishVibrate
        finishNotify = prefs.finishNotify
        finishAlarmKit = prefs.finishAlarmKit
        showSceneOnSurfaces = prefs.showSceneOnSurfaces
        customScenes = prefs.customScenes()
        standRitual = P0Features.getStandRitual()
        alertProfile = P0Features.getAlertProfile()
        nudgeEnabled = RetentionFeatures.getNudgeEnabled()
        nudgeHour = RetentionFeatures.getNudgeHour()
        nudgeDays = RetentionFeatures.getNudgeDays()
        focusQuietEnabled = RetentionFeatures.getFocusQuietEnabled()
        focusQuietStart = RetentionFeatures.getFocusQuietStart()
        focusQuietEnd = RetentionFeatures.getFocusQuietEnd()
        invalidatePickerCache()
        refreshSuggested()
        refreshTodayStats()
        recordsEpoch += 1
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        cloud.schedulePushPrefs()
    }

    func refreshInAppNudge() {
        showInAppNudge = RetentionFeatures.shouldShowInAppNudgeBanner()
    }

    func dismissInAppNudge() {
        RetentionFeatures.dismissInAppNudgeForToday()
        showInAppNudge = false
    }

    func dismissMilestoneToast() {
        milestoneToastN = nil
        if pendingRitual {
            pendingRitual = false
            showRitual = true
        }
    }

    func refreshDailyNudgeSchedule() {
        NotificationService.refreshDailyNudge(
            title: t("nudgeNotifTitle"),
            body: t("nudgeNotifBody")
        )
    }

    func dismissRitual() {
        showRitual = false
        pendingRitual = false
        ritualUp = false
        ritualStretch = false
        ritualLeave = false
    }

    func setStorageMode(_ mode: String) {
        if mode == PrefsStore.modeCloud {
            storageSyncStatus = t("storageSyncing")
            Task {
                let ok = await cloud.enableCloud()
                if ok {
                    reloadPrefsFromStore()
                    recordsEpoch += 1
                    refreshTodayStats()
                    refreshSuggested()
                    storageMode = prefs.storageMode
                    storageSyncStatus = t("storageSyncOk")
                } else {
                    storageMode = prefs.storageMode
                    storageSyncStatus = t("storageSyncFail")
                }
            }
            return
        }
        cloud.disableCloud()
        storageMode = PrefsStore.modeLocal
        storageSyncStatus = ""
    }

    func recoveryCode() -> String { prefs.formatRecoveryCode() }

    /// Returns `(ok, invalidFormat)`.
    func restoreWithCode(_ code: String) async -> (Bool, Bool) {
        storageSyncStatus = t("storageSyncing")
        let err = await cloud.restoreWithCode(code)
        if err == nil {
            reloadPrefsFromStore()
            recordsEpoch += 1
            refreshTodayStats()
            refreshSuggested()
            storageMode = prefs.storageMode
            storageSyncStatus = t("storageRestoreOk")
            return (true, false)
        }
        if err == "invalid" {
            storageSyncStatus = t("storageRestoreInvalid")
            return (false, true)
        }
        storageMode = prefs.storageMode
        storageSyncStatus = t("storageRestoreFail")
        return (false, false)
    }

    func exportLocalBackupJson() throws -> String {
        try LocalBackup.backupToJson(prefs: prefs, history: HistoryStore.shared)
    }

    @discardableResult
    func applyLocalBackup(_ snapshot: Any) -> Bool {
        guard LocalBackup.applyBackup(snapshot, prefs: prefs, history: HistoryStore.shared) else {
            return false
        }
        reloadPrefsFromStore()
        recordsEpoch += 1
        refreshTodayStats()
        refreshSuggested()
        return true
    }

    private func reloadPrefsFromStore() {
        let saved = prefs.locale
        if !saved.isEmpty {
            locale = I18n.resolve(
                catalog: catalog,
                saved: saved,
                preferredLanguages: Locale.preferredLanguages
            )
        }
        WidgetShared.setLocale(locale)
        PlatformCapabilities.reloadHomeWidget()
        ambient = prefs.ambient
        AmbientPlayer.shared.setMode(ambient)
        finishTone = prefs.finishTone
        finishVibrate = prefs.finishVibrate
        finishNotify = prefs.finishNotify
        finishAlarmKit = prefs.finishAlarmKit
        showSceneOnSurfaces = prefs.showSceneOnSurfaces
        standRitual = P0Features.getStandRitual()
        alertProfile = P0Features.getAlertProfile()
        nudgeEnabled = RetentionFeatures.getNudgeEnabled()
        nudgeHour = RetentionFeatures.getNudgeHour()
        nudgeDays = RetentionFeatures.getNudgeDays()
        focusQuietEnabled = RetentionFeatures.getFocusQuietEnabled()
        focusQuietStart = RetentionFeatures.getFocusQuietStart()
        focusQuietEnd = RetentionFeatures.getFocusQuietEnd()
        customMin = prefs.customMin(fallback: catalog.defaultMin)
        customScenes = prefs.customScenes()
        storageMode = prefs.storageMode
        invalidatePickerCache()
        refreshInAppNudge()
        refreshDailyNudgeSchedule()
        publishSurfacePrefs()
    }

    var dialTimeText: String {
        if inOvertime {
            return "+\(formatOvertime(overtimeMs))"
        }
        return format(remainMs)
    }

    func formatOvertime(_ ms: Int64) -> String {
        let totalSec = max(0, ms / 1000)
        let h = totalSec / 3600
        let m = (totalSec % 3600) / 60
        let s = totalSec % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        if m > 0 {
            return String(format: "%d:%02d", m, s)
        }
        return String(format: "0:%02d", s)
    }

    var canIgnoreFinish: Bool {
        phase == .done && (lastRecordedSessionId ?? 0) > 0
    }

    func ignoreLastSession() {
        guard let id = lastRecordedSessionId, id > 0 else { return }
        let clientId = history.deleteSession(id: id)
        cloud.scheduleDeleteSession(clientId: clientId)
        lastRecordedSessionId = nil
        // Ignored sessions must not count toward overtime insight.
        overtimeInsightRecorded = true
        recordsEpoch += 1
        refreshTodayStats()
        refreshSuggested()
        resetToIdleAfterFinish()
    }

    private func resetToIdleAfterFinish() {
        stopTicker()
        NotificationService.cancelFinish()
        FinishAlarmService.cancel()
        AlertService.shared.stop()
        LiveActivityController.shared.end()
        finishedHandled = false
        clearOvertimeState(recordInsight: false)
        remainMs = totalMs
        running = false
        finished = false
        dismissRitual()
        PlatformCapabilities.setIdleTimerDisabled(false)
        publishHomeWidget(reload: true)
        refreshPhase()
        resumeAmbientAfterAlertIfNeeded()
    }

    /// Finalize overtime: write elapsed, record weekly insight once, refresh Records.
    private func commitOvertimeToHistoryIfNeeded() {
        syncOvertimeElapsedToHistory(pushAndRefresh: true)
        finalizeOvertimeInsightIfNeeded()
    }

    private func syncOvertimeElapsedToHistory(pushAndRefresh: Bool) {
        guard inOvertime, let id = lastRecordedSessionId, id > 0 else { return }
        let elapsed = totalMs + max(0, overtimeMs)
        guard elapsed != lastCommittedElapsedMs else {
            if pushAndRefresh { cloud.schedulePushSessions() }
            return
        }
        lastCommittedElapsedMs = elapsed
        history.updateSessionElapsed(id: id, elapsedMs: elapsed)
        if pushAndRefresh {
            cloud.schedulePushSessions()
            recordsEpoch += 1
            refreshTodayStats()
        } else {
            cloud.schedulePushSessions()
        }
    }

    private func finalizeOvertimeInsightIfNeeded() {
        guard !overtimeInsightRecorded, overtimeMs > 0 else { return }
        overtimeInsightRecorded = true
        P0Features.recordOvertime(overtimeMs)
    }

    func consumePendingScene() {
        guard let pending = pendingSceneId, !running else { return }
        pendingSceneId = nil
        let shouldStart = pendingAutoStart
        pendingAutoStart = false
        guard WidgetShared.isPlausibleSceneId(pending) else { return }
        selectScene(pending)
        if shouldStart {
            Task {
                await NotificationService.ensureAuthorized()
                start()
            }
        }
    }

    @discardableResult
    func upsertCustomScene(id: String?, name: String, minutes: Int) -> CustomScene? {
        let trimmed = CustomScene.normalizedName(name)
        guard !trimmed.isEmpty else { return nil }
        let n = CustomScene.clampMinutes(minutes)
        let saved: CustomScene
        if let id, let idx = customScenes.firstIndex(where: { $0.id == id }) {
            customScenes[idx].name = trimmed
            customScenes[idx].min = n
            saved = customScenes[idx]
            if activeSceneId == id, !running {
                setPreset(minutes: n, sceneId: id)
            }
        } else {
            guard customScenes.count < CustomScene.maxCount else { return nil }
            saved = CustomScene(id: CustomScene.makeId(), name: trimmed, min: n)
            customScenes.insert(saved, at: 0)
            if !running {
                pendingSceneId = saved.id
            }
        }
        persistCustomScenes()
        refreshSuggested()
        customMin = n
        prefs.setCustomMin(n)
        return saved
    }

    func deleteCustomScene(id: String) {
        customScenes.removeAll { $0.id == id }
        persistCustomScenes()
        refreshSuggested()
        if pendingSceneId == id { pendingSceneId = nil }
        if activeSceneId == id {
            activeSceneId = nil
        }
    }

    func queueCustomScene(_ id: String) {
        guard customScenes.contains(where: { $0.id == id }) else { return }
        pendingSceneId = id
    }

    private func persistCustomScenes() {
        prefs.setCustomScenes(customScenes)
        customScenes = prefs.customScenes()
        cloud.schedulePushPrefs()
    }

    /// One-shot: turn the old single custom duration into a named scene.
    private func migrateLegacyCustomMinIfNeeded() {
        guard !prefs.customScenesMigrated else { return }
        defer { prefs.markCustomScenesMigrated() }
        guard customScenes.isEmpty else { return }
        let legacy = prefs.customMin(fallback: catalog.defaultMin)
        guard legacy != catalog.defaultMin else { return }
        let name = t("customSceneMigratedName")
        let scene = CustomScene(id: CustomScene.makeId(), name: name, min: legacy)
        customScenes = [scene]
        prefs.setCustomScenes(customScenes)
    }

    func scenes(inGroup groupId: String) -> [SceneDTO] {
        ensurePickerCache()
        return cachedScenesByGroup[groupId] ?? []
    }

    private func sceneDTO(for id: String) -> SceneDTO? {
        if let custom = customScenes.first(where: { $0.id == id }) {
            return SceneDTO(
                id: custom.id,
                min: custom.min,
                group: SceneRanker.groupId,
                labelKey: custom.id,
                titleKey: custom.id,
                doneKey: nil
            )
        }
        guard let scene = catalog.scenes.first(where: { $0.id == id }) else { return nil }
        return SceneDTO(
            id: scene.id,
            min: scene.min,
            group: SceneRanker.groupId,
            labelKey: scene.labelKey,
            titleKey: scene.titleKey,
            doneKey: scene.doneKey
        )
    }

    func sceneTitle(for id: String?) -> String? {
        guard let id, !id.isEmpty else { return nil }
        if let custom = customScenes.first(where: { $0.id == id }) {
            return custom.name
        }
        if let scene = catalog.scenes.first(where: { $0.id == id }) {
            return t(scene.titleKey)
        }
        return nil
    }

    func sceneLabel(for id: String?) -> String? {
        guard let id, !id.isEmpty else { return nil }
        if let custom = customScenes.first(where: { $0.id == id }) {
            return "\(custom.name) · \(custom.min) \(t("customUnit"))"
        }
        if let scene = catalog.scenes.first(where: { $0.id == id }) {
            return t(scene.labelKey)
        }
        return nil
    }

    func refreshTodayStats() {
        let previousCount = statsCount
        let stats = history.todayStats()
        statsCount = stats.count
        statsMs = stats.ms
        let streak = history.streakDays()
        canRecoverStreak = statsCount <= 0 && RetentionFeatures.canRecoverStreakToday()
        WidgetShared.setRetentionStats(todayCount: statsCount, streakDays: streak)
        publishHomeWidget(reload: true)
        // Use freshly loaded today count — avoid a second todayStats() inside nudge helpers.
        showInAppNudge = RetentionFeatures.shouldShowInAppNudgeBanner(todayCount: statsCount)
        if previousCount <= 0, statsCount > 0 {
            refreshDailyNudgeSchedule()
        }
    }

    /// Push timer remain into App Group for the home widget (Live Activity uses endAt natively).
    private func publishHomeWidget(reload: Bool) {
        if running {
            WidgetShared.setTimerState(running: true, endAt: endAt, remainMs: remainMs)
        } else if remainMs > 0, totalMs > 0, remainMs <= totalMs, !finished {
            WidgetShared.setTimerState(running: false, endAt: nil, remainMs: remainMs)
        } else {
            WidgetShared.clearTimerState()
        }
        if reload {
            PlatformCapabilities.reloadHomeWidget()
        }
        WatchSessionBridge.shared.pushSnapshot()
    }

    func deleteHistorySession(id: Int64) {
        let clientId = history.deleteSession(id: id)
        cloud.scheduleDeleteSession(clientId: clientId)
        recordsEpoch += 1
        refreshTodayStats()
        refreshSuggested()
    }

    func clearAllHistory() {
        history.clearHistory()
        cloud.scheduleClearSessions()
        recordsEpoch += 1
        refreshTodayStats()
        refreshSuggested()
    }

    func setPreset(minutes: Int, sceneId: String?) {
        guard !running else { return }
        if inOvertime {
            commitOvertimeToHistoryIfNeeded()
            clearOvertimeState(recordInsight: false)
        }
        finishedHandled = false
        lastRecordedSessionId = nil
        let total = Int64(max(1, minutes)) * 60_000
        totalMs = total
        remainMs = total
        finished = false
        activeSceneId = sceneId
        refreshPhase()
    }

    func selectScene(_ id: String) {
        if let custom = customScenes.first(where: { $0.id == id }) {
            customMin = custom.min
            prefs.setCustomMin(custom.min)
            setPreset(minutes: custom.min, sceneId: custom.id)
            return
        }
        guard let scene = catalog.scenes.first(where: { $0.id == id }) else { return }
        customMin = scene.min
        prefs.setCustomMin(scene.min)
        setPreset(minutes: scene.min, sceneId: scene.id)
    }

    func toggleStart() {
        if finished && !running {
            commitOvertimeToHistoryIfNeeded()
            clearOvertimeState(recordInsight: false)
            lastRecordedSessionId = nil
            remainMs = totalMs
            finished = false
            finishedHandled = false
            Task {
                await NotificationService.ensureAuthorized()
                start()
            }
            return
        }
        if running {
            pause()
        } else {
            Task {
                await NotificationService.ensureAuthorized()
                start()
            }
        }
    }

    func reset() {
        commitOvertimeToHistoryIfNeeded()
        stopTicker()
        NotificationService.cancelFinish()
        FinishAlarmService.cancel()
        AlertService.shared.stop()
        LiveActivityController.shared.end()
        finishedHandled = false
        clearOvertimeState(recordInsight: false)
        lastRecordedSessionId = nil
        remainMs = totalMs
        running = false
        finished = false
        endAt = nil
        prefs.clearRunningSession()
        WidgetShared.clearSession()
        PlatformCapabilities.setIdleTimerDisabled(false)
        refreshPhase()
        publishHomeWidget(reload: true)
        resumeAmbientAfterAlertIfNeeded()
    }

    func realert() {
        let alerts = resolvedFinishAlerts()
        playFinishAlert(alerts: alerts)
    }

    private func playFinishAlert(alerts: P0Features.FinishAlerts) {
        AmbientPlayer.shared.suspend()
        AlertService.shared.play(
            durationMs: catalog.alertDurationMs,
            withSound: alerts.withTone,
            withVibrate: alerts.withVibrate
        )
        let delayMs = catalog.alertDurationMs
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(delayMs))
            self?.resumeAmbientAfterAlertIfNeeded()
        }
    }

    private func resumeAmbientAfterAlertIfNeeded() {
        guard ambient != "off" else { return }
        AmbientPlayer.shared.resumeIfNeeded()
    }

    private func clearOvertimeState(recordInsight: Bool = true) {
        if recordInsight {
            finalizeOvertimeInsightIfNeeded()
        }
        inOvertime = false
        overtimeMs = 0
        overtimeStart = nil
        overtimeLAStreak = nil
        overtimeLARitualHint = nil
        overtimeInsightRecorded = false
        lastCommittedElapsedMs = 0
        prefs.clearOvertimeSession()
    }

    private func persistOvertimeSession() {
        guard inOvertime, let start = overtimeStart else { return }
        prefs.saveOvertimeSession(
            startAt: start,
            totalMs: totalMs,
            overtimeMs: overtimeMs,
            sceneId: activeSceneId,
            sessionId: lastRecordedSessionId ?? 0
        )
    }

    private func restorePersistedOvertimeIfNeeded() {
        guard !running, !finished, !inOvertime else { return }
        // Prefer an in-flight countdown/pause snapshot over stale overtime.
        if prefs.loadRunningSession() != nil {
            prefs.clearOvertimeSession()
            return
        }
        guard let snap = prefs.loadOvertimeSession() else { return }
        // Drop ghost overtime for deleted / invalid sessions.
        if snap.sessionId > 0, history.clientIdOf(id: snap.sessionId).isEmpty {
            prefs.clearOvertimeSession()
            return
        }
        totalMs = snap.totalMs
        activeSceneId = snap.sceneId
        lastRecordedSessionId = snap.sessionId > 0 ? snap.sessionId : nil
        overtimeStart = snap.startAt
        overtimeMs = max(0, Int64(-snap.startAt.timeIntervalSinceNow * 1000))
        inOvertime = true
        finished = true
        finishedHandled = true
        overtimeInsightRecorded = false
        lastCommittedElapsedMs = 0
        remainMs = 0
        endAt = nil
        prefs.clearRunningSession()
        overtimeLAStreak = history.streakDays()
        overtimeLARitualHint = ritualLockScreenHint()
        PlatformCapabilities.setIdleTimerDisabled(true)
        LiveActivityController.shared.ensureOvertime(
            sceneId: activeSceneId ?? "toilet",
            sceneTitle: notifySceneName(),
            overtimeMs: overtimeMs,
            todayCount: statsCount,
            streakDays: overtimeLAStreak,
            ritualHint: overtimeLARitualHint
        )
        if tickTask == nil { startTicker() }
        refreshPhase()
        publishHomeWidget(reload: true)
    }

    private func start() {
        guard remainMs > 0 else { return }
        finishedHandled = false
        let end = Date().addingTimeInterval(Double(remainMs) / 1000.0)
        endAt = end
        running = true
        finished = false
        PlatformCapabilities.setIdleTimerDisabled(true)
        persistRunningSession()
        let vars = notifyVars()
        let alerts = resolvedFinishAlerts()
        if alerts.withNotify {
            NotificationService.scheduleFinish(
                at: end,
                title: t("notifyTitle", vars),
                body: notifyBodyText(vars),
                withSound: alerts.withTone,
                sceneId: activeSceneId
            )
        }
        FinishAlarmService.syncWithCurrentSession()
        startTicker()
        refreshPhase()
        let title = notifySceneName()
        LiveActivityController.shared.start(
            sceneId: activeSceneId ?? "toilet",
            sceneTitle: title,
            endAt: end,
            remainMs: remainMs
        )
        // LA uses Text(timerInterval:) — no per-tick updates. Home widget gets endAt once.
        publishHomeWidget(reload: true)
    }

    private func pause() {
        guard running, let endAt else { return }
        remainMs = max(0, Int64(endAt.timeIntervalSinceNow * 1000))
        running = false
        self.endAt = nil
        stopTicker()
        NotificationService.cancelFinish()
        FinishAlarmService.cancel()
        PlatformCapabilities.setIdleTimerDisabled(false)
        persistRunningSession()
        refreshPhase()
        LiveActivityController.shared.update(
            endAt: Date().addingTimeInterval(Double(remainMs) / 1000.0),
            remainMs: remainMs,
            running: false,
            sceneTitle: notifySceneName()
        )
        publishHomeWidget(reload: true)
    }

    private func persistRunningSession() {
        let updatedAt = Date().timeIntervalSince1970
        prefs.saveRunningSession(
            running: running,
            endAt: endAt,
            totalMs: totalMs,
            remainMs: remainMs,
            sceneId: activeSceneId,
            updatedAt: updatedAt
        )
        if running || (remainMs > 0 && totalMs > 0 && remainMs <= totalMs && !finished) {
            WidgetShared.saveSession(
                running: running,
                endAt: endAt,
                remainMs: remainMs,
                totalMs: totalMs,
                sceneId: activeSceneId,
                sceneTitle: notifySceneName(),
                updatedAt: updatedAt
            )
        }
    }

    private func publishSurfacePrefs() {
        WidgetShared.privacyAccepted = privacyAccepted
        WidgetShared.showSceneNames = showSceneOnSurfaces
        WidgetShared.finishNotify = finishNotify
        WidgetShared.finishTone = finishTone
        WidgetShared.finishAlarmKit = finishAlarmKit
    }

    private func observeSurfaceChanges() {
        guard surfaceObserver == nil else { return }
        surfaceObserver = NotificationCenter.default.addObserver(
            forName: WidgetShared.surfaceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.applySurfaceSessionIfNeeded()
            }
        }
        TimerSurfaceDarwin.observe { [weak self] in
            Task { @MainActor in
                self?.applySurfaceSessionIfNeeded()
            }
        }
    }

    /// Pull pause / resume / reset / start that happened on lock screen, widgets, or Control Center.
    func applySurfaceSessionIfNeeded() {
        guard !applyingSurface else { return }
        guard WidgetShared.sessionKnown else { return }
        let group = WidgetShared.loadSession()
        let prefsUpdated = prefs.sessionUpdatedAt
        guard group.updatedAt > prefsUpdated + 0.001 else { return }
        applyingSurface = true
        defer { applyingSurface = false }
        if inOvertime || finished {
            guard group.active else { return }
            clearOvertimeState(recordInsight: false)
            finished = false
            finishedHandled = false
        }
        if !group.active {
            if running || remainMs < totalMs {
                stopTicker()
                NotificationService.cancelFinish()
                FinishAlarmService.cancel()
                LiveActivityController.shared.end()
                running = false
                finished = false
                endAt = nil
                remainMs = totalMs
                prefs.clearRunningSession()
                prefs.markSessionUpdatedAt(group.updatedAt)
                PlatformCapabilities.setIdleTimerDisabled(false)
                refreshPhase()
                publishHomeWidget(reload: true)
            } else {
                prefs.markSessionUpdatedAt(group.updatedAt)
            }
            return
        }
        totalMs = group.totalMs > 0 ? group.totalMs : totalMs
        activeSceneId = group.sceneId ?? activeSceneId
        remainMs = group.remainMs
        if group.running, let end = group.endAt, remainMs > 0 {
            endAt = end
            running = true
            finished = false
            finishedHandled = false
            remainMs = max(0, Int64(end.timeIntervalSinceNow * 1000))
            prefs.saveRunningSession(
                running: true,
                endAt: end,
                totalMs: totalMs,
                remainMs: remainMs,
                sceneId: activeSceneId,
                updatedAt: group.updatedAt
            )
            PlatformCapabilities.setIdleTimerDisabled(remainMs > 0)
            if remainMs <= 0 {
                handleFinish(fromTicker: false)
                return
            }
            if tickTask == nil { startTicker() }
            refreshPhase()
            FinishAlarmService.syncWithCurrentSession()
            LiveActivityController.shared.ensureRunning(
                sceneId: activeSceneId ?? "toilet",
                sceneTitle: notifySceneName(),
                endAt: end,
                remainMs: remainMs
            )
            publishHomeWidget(reload: true)
            return
        }
        running = false
        finished = false
        endAt = nil
        stopTicker()
        FinishAlarmService.cancel()
        prefs.saveRunningSession(
            running: false,
            endAt: nil,
            totalMs: totalMs,
            remainMs: remainMs,
            sceneId: activeSceneId,
            updatedAt: group.updatedAt
        )
        PlatformCapabilities.setIdleTimerDisabled(false)
        refreshPhase()
        LiveActivityController.shared.update(
            endAt: Date().addingTimeInterval(Double(remainMs) / 1000.0),
            remainMs: remainMs,
            running: false,
            sceneTitle: notifySceneName()
        )
        publishHomeWidget(reload: true)
    }

    private func restorePersistedSessionIfNeeded() {
        guard !running, !finished, !inOvertime else { return }
        if WidgetShared.sessionKnown, WidgetShared.sessionUpdatedAt > prefs.sessionUpdatedAt + 0.001 {
            applySurfaceSessionIfNeeded()
            return
        }
        guard let snap = prefs.loadRunningSession() else { return }
        totalMs = snap.totalMs
        activeSceneId = snap.sceneId
        if snap.running, let end = snap.endAt {
            endAt = end
            running = true
            finished = false
            finishedHandled = false
            remainMs = max(0, Int64(end.timeIntervalSinceNow * 1000))
            PlatformCapabilities.setIdleTimerDisabled(remainMs > 0)
            refreshPhase()
            publishHomeWidget(reload: true)
        } else if !snap.running, snap.remainMs > 0 {
            remainMs = snap.remainMs
            running = false
            finished = false
            endAt = nil
            WidgetShared.saveSession(
                running: false,
                endAt: nil,
                remainMs: remainMs,
                totalMs: totalMs,
                sceneId: activeSceneId,
                sceneTitle: notifySceneName(),
                updatedAt: snap.updatedAt
            )
            refreshPhase()
            publishHomeWidget(reload: true)
        }
    }

    private var lastPublishedDial: String = ""

    private func startTicker() {
        stopTicker()
        lastPublishedDial = ""
        tickTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                self.onTick()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    private func stopTicker() {
        tickTask?.cancel()
        tickTask = nil
    }

    private func onTick() {
        if inOvertime, let overtimeStart {
            let next = max(0, Int64(-overtimeStart.timeIntervalSinceNow * 1000))
            let dial = "+" + formatOvertime(next)
            // Publish only when the displayed clock string changes (~1Hz).
            guard dial != lastPublishedDial else { return }
            lastPublishedDial = dial
            overtimeMs = next
            // Phase stays `.done` — skip refreshPhase to avoid 1Hz Observation churn.
            LiveActivityController.shared.updateOvertime(
                overtimeMs: next,
                sceneTitle: notifySceneName(),
                todayCount: statsCount,
                streakDays: overtimeLAStreak,
                ritualHint: overtimeLARitualHint
            )
            return
        }
        guard running, let endAt else { return }
        let remain = max(0, Int64(endAt.timeIntervalSinceNow * 1000))
        if remain <= 0 {
            remainMs = 0
            handleFinish(fromTicker: true)
            return
        }
        let dial = format(remain)
        guard dial != lastPublishedDial else { return }
        lastPublishedDial = dial
        remainMs = remain
        refreshPhase()
    }

    private func handleFinish(fromTicker: Bool) {
        guard !finishedHandled else { return }
        finishedHandled = true
        stopTicker()
        NotificationService.cancelFinish()
        running = false
        finished = true
        remainMs = 0
        endAt = nil
        prefs.clearRunningSession()
        WidgetShared.clearSession()
        PlatformCapabilities.setIdleTimerDisabled(false)
        let recordedId = history.recordSession(elapsedMs: totalMs, sceneId: activeSceneId ?? "")
        // SQLite failure returns 0 — do not expose a fake "ignore" affordance.
        lastRecordedSessionId = recordedId > 0 ? recordedId : nil
        cloud.schedulePushSessions()
        refreshTodayStats()
        refreshSuggested()
        recordsEpoch += 1
        let streak = history.streakDays()
        if let hit = RetentionFeatures.consumeNewMilestone(streak) {
            milestoneToastN = hit
        }
        let alerts = resolvedFinishAlerts()
        // Always play tone/haptic so background expiry still feels finished when the user returns.
        // Skip presentNow on reconcile to avoid a duplicate banner if the scheduled notification already fired.
        playFinishAlert(alerts: alerts)
        if fromTicker, alerts.withNotify, WidgetShared.finishAlarmId == nil {
            let vars = notifyVars()
            NotificationService.presentNow(
                title: t("notifyTitle", vars),
                body: notifyBodyText(vars),
                withSound: alerts.withTone,
                sceneId: activeSceneId
            )
        }
        let ritualHint = ritualLockScreenHint()
        overtimeLAStreak = streak
        overtimeLARitualHint = ritualHint
        overtimeInsightRecorded = false
        lastCommittedElapsedMs = 0
        // Keep Live Activity through overtime (denser lock-screen: +elapsed + ritual).
        LiveActivityController.shared.enterOvertime(
            sceneTitle: notifySceneName(),
            overtimeMs: 0,
            todayCount: statsCount,
            streakDays: streak,
            ritualHint: ritualHint
        )
        publishHomeWidget(reload: true)
        inOvertime = true
        overtimeStart = Date()
        overtimeMs = 0
        persistOvertimeSession()
        PlatformCapabilities.setIdleTimerDisabled(true)
        startTicker()
        refreshPhase()
        maybeShowRitual()
    }

    private func maybeShowRitual() {
        guard P0Features.getStandRitual() == P0Features.ritualBasic else { return }
        ritualUp = false
        ritualStretch = false
        ritualLeave = false
        if milestoneToastN != nil {
            pendingRitual = true
            showRitual = false
        } else {
            pendingRitual = false
            showRitual = true
        }
    }

    func sessionMinutes() -> Int {
        max(1, Int((Double(totalMs) / 60_000.0).rounded()))
    }

    func notifySceneName() -> String {
        sceneTitle(for: activeSceneId) ?? t("sceneToiletTitle")
    }

    private func notifyVars() -> [String: String] {
        let scene = showSceneOnSurfaces ? notifySceneName() : t("liveViewBrandSafe")
        return ["n": "\(sessionMinutes())", "scene": scene]
    }

    private func notifyBodyText(_ vars: [String: String]) -> String {
        var body = catalog.notifyBodyText(locale: locale, sceneId: activeSceneId, vars: vars)
        if let hint = ritualLockScreenHint(), !hint.isEmpty {
            body = "\(body) · \(hint)"
        }
        return body
    }

    /// Short ritual nudge for lock-screen notification / Live Activity (P2).
    /// Lock surfaces stay generic unless the user opted in to scene names.
    private func ritualLockScreenHint() -> String? {
        guard P0Features.getStandRitual() == P0Features.ritualBasic else { return nil }
        if showSceneOnSurfaces {
            return t(ritualPackForActiveScene().titleKey)
        }
        return t("standRitualTitle")
    }

    private func statusDoneText() -> String {
        catalog.statusDoneText(locale: locale, sceneId: activeSceneId)
    }

    func ritualPackForActiveScene() -> P0Features.RitualPack {
        let group = catalog.scenes.first(where: { $0.id == activeSceneId })?.group
        return P0Features.resolveRitualPack(sceneId: activeSceneId, sceneGroup: group)
    }

    func format(_ ms: Int64) -> String {
        let totalSec = max(0, ms / 1000)
        let m = totalSec / 60
        let s = totalSec % 60
        return String(format: "%d:%02d", m, s)
    }

    var menuBarTimeText: String {
        if running || remainMs > 0 && remainMs < totalMs {
            return format(remainMs)
        }
        return format(totalMs)
    }

    var menuBarLabel: String {
        if running || (remainMs > 0 && remainMs < totalMs) {
            return format(remainMs)
        }
        return t("liveViewBrandSafe")
    }

    func statsMinutes() -> Int {
        if statsMs <= 0 { return 0 }
        return max(1, Int((statsMs + 59_999) / 60_000))
    }

    var brandTitle: String {
        sceneTitle(for: activeSceneId) ?? t("brandTitle")
    }

    var statusText: String {
        switch phase {
        case .done:
            if inOvertime {
                return t("statusOvertime", ["n": formatOvertime(overtimeMs)])
            }
            return statusDoneText()
        case .warn: return t("statusWarn")
        case .running: return t("statusRunning")
        case .paused: return t("statusPaused")
        case .idle: return t("statusIdle")
        }
    }

    var startLabel: String {
        if finished && !running { return t("again") }
        if running { return t("pause") }
        if phase == .paused { return t("resume") }
        return t("start")
    }

    /// Reset affordance without reading `remainMs` (keeps action chrome off the dial tick path).
    var canReset: Bool {
        running || finished || inOvertime || phase == .paused
    }

    var canEditSetup: Bool { !running }

    private func refreshPhase() {
        let next: TimerPhase
        if finished || inOvertime || (remainMs <= 0 && !running) {
            next = .done
        } else if running && remainMs > 0 && remainMs <= 60_000 {
            next = .warn
        } else if running {
            next = .running
        } else if remainMs < totalMs {
            next = .paused
        } else {
            next = .idle
        }
        if phase != next {
            phase = next
        }
    }
}
