import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct MineView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var sheet: MineSheet?
    @State private var sceneEditor: SceneEditor?
    @State private var editorName = ""
    @State private var editorMinutes = "5"
    @State private var showBeianAlert = false
    @State private var showCloudConfirm = false
    @State private var backupRevealed = false
    @State private var restoreRevealed = false
    @State private var restoreCode = ""
    @State private var promptRecoveryOnce = false
    @State private var overtimeInsight = P0Features.getShowOvertimeInsight()
    @State private var localBackupShareURL: URL?
    @State private var showLocalBackupShare = false
    @State private var showLocalBackupImporter = false
    @State private var pendingLocalBackup: [String: Any]?
    @State private var showLocalBackupConfirm = false
    @State private var localBackupStatus = ""

    private enum MineSheet: String, Identifiable {
        case lang, sound, storage, customScenes, feedback, standRitual, alertProfile, nudgeHour, nudgeDays
        case quietStart, quietEnd, profiles
        var id: String { rawValue }
    }

    @State private var profileNameDraft = ""
    @State private var showProfileAdd = false
    @State private var packAppliedToast = false

    private enum SceneEditor: Identifiable, Hashable {
        case add
        case edit(CustomScene)

        var id: String {
            switch self {
            case .add: return "add"
            case .edit(let scene): return scene.id
            }
        }
    }

    private let soundIds = ["off", "rain", "waves", "clock"]
    private let quickMins = [3, 5, 10, 15, 25]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    prefRow(model.t("langLabel"), value: model.catalog.t(model.locale, "nativeName")) {
                        sheet = .lang
                    }
                    prefRow(model.t("ambientLabel"), value: ambientLabel(model.ambient)) {
                        sheet = .sound
                    }
                    prefRow(model.t("customScenesLabel"), value: customScenesValue) {
                        sheet = .customScenes
                    }
                } header: {
                    Text(model.t("mineSectionPrefs"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                }

                Section {
                    // Order aligned with Harmony / Android / MP:
                    // tone → vibrate → notify → overtime insight → alert profile
                    alertToggleRow(model.t("prefFinishTone"), isOn: alertBinding(
                        get: { model.finishTone },
                        set: { model.setFinishTone($0) }
                    ))
                    alertToggleRow(model.t("prefFinishVibrate"), isOn: alertBinding(
                        get: { model.finishVibrate },
                        set: { model.setFinishVibrate($0) }
                    ))
                    alertToggleRow(model.t("prefFinishNotify"), isOn: alertBinding(
                        get: { model.finishNotify },
                        set: { model.setFinishNotify($0) }
                    ))
                    alertToggleRow(model.t("prefOvertimeInsight"), isOn: $overtimeInsight)
                    prefRow(model.t("alertProfileLabel"), value: alertProfileValue) {
                        sheet = .alertProfile
                    }
                } header: {
                    Text(model.t("prefAlertsSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    Text(model.t("alertProfileHint"))
                        .font(FiveMinFont.ui(12))
                        .foregroundStyle(FiveMinColor.muted)
                }

                Section {
                    prefRow(model.t("standRitualLabel"), value: standRitualValue) {
                        sheet = .standRitual
                    }
                } header: {
                    Text(model.t("standRitualSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                }

                Section {
                    alertToggleRow(model.t("nudgeEnabled"), isOn: Binding(
                        get: { model.nudgeEnabled },
                        set: { model.setNudgeEnabled($0) }
                    ))
                    if model.nudgeEnabled {
                        prefRow(model.t("nudgeHourLabel"), value: nudgeHourValue) {
                            sheet = .nudgeHour
                        }
                        prefRow(model.t("nudgeDaysLabel"), value: nudgeDaysValue) {
                            sheet = .nudgeDays
                        }
                    }
                } header: {
                    Text(model.t("nudgeSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    Text(model.t("nudgeHint"))
                        .font(FiveMinFont.ui(12))
                        .foregroundStyle(FiveMinColor.muted)
                }

                Section {
                    alertToggleRow(model.t("focusQuietEnabled"), isOn: Binding(
                        get: { model.focusQuietEnabled },
                        set: { model.setFocusQuietEnabled($0) }
                    ))
                    if model.focusQuietEnabled {
                        prefRow(model.t("focusQuietStart"), value: String(format: "%02d:00", model.focusQuietStart)) {
                            sheet = .quietStart
                        }
                        prefRow(model.t("focusQuietEnd"), value: String(format: "%02d:00", model.focusQuietEnd)) {
                            sheet = .quietEnd
                        }
                    }
                } header: {
                    Text(model.t("focusQuietSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    Text(model.t("focusQuietHint"))
                        .font(FiveMinFont.ui(12))
                        .foregroundStyle(FiveMinColor.muted)
                }

                Section {
                    ForEach(model.profiles) { profile in
                        Button {
                            model.switchLightProfile(id: profile.id)
                        } label: {
                            HStack {
                                Text(profile.name)
                                    .foregroundStyle(FiveMinColor.ink)
                                Spacer()
                                if profile.id == model.activeProfileId {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(FiveMinColor.brand)
                                } else {
                                    Text(model.t("profileSwitch"))
                                        .font(FiveMinFont.ui(13))
                                        .foregroundStyle(FiveMinColor.muted)
                                }
                            }
                        }
                    }
                    if model.profiles.isEmpty {
                        Text(model.t("profileDefault"))
                            .foregroundStyle(FiveMinColor.muted)
                    }
                    Button {
                        profileNameDraft = ""
                        showProfileAdd = true
                    } label: {
                        Text(model.t("profileAdd"))
                    }
                    .disabled(model.profiles.count >= PrefsStore.maxProfiles)
                } header: {
                    Text(model.t("profileSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    Text(model.t("profileHint"))
                        .font(FiveMinFont.ui(12))
                        .foregroundStyle(FiveMinColor.muted)
                }

                Section {
                    prefRow(
                        model.t("storageModeLabel"),
                        value: model.storageMode == PrefsStore.modeCloud
                            ? model.t("storageModeCloud")
                            : model.t("storageModeLocal")
                    ) {
                        sheet = .storage
                    }

                    if model.storageMode == PrefsStore.modeCloud, !model.recoveryCode().isEmpty {
                        DisclosureGroup(isExpanded: $backupRevealed) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(model.recoveryCode())
                                    .font(FiveMinFont.ui(12))
                                    .monospaced()
                                    .foregroundStyle(FiveMinColor.ink)
                                    .textSelection(.enabled)
                                    .lineSpacing(4)
                                Text(model.t("storageBackupHint"))
                                    .font(FiveMinFont.ui(12))
                                    .foregroundStyle(FiveMinColor.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                                Button {
                                    UIPasteboard.general.string = model.recoveryCode()
                                } label: {
                                    Text(model.t("storageBackupCopy"))
                                }
                                .buttonStyle(PrimaryButtonStyle())
                            }
                            .padding(.vertical, 4)
                        } label: {
                            Text(model.t("storageBackupShow"))
                                .font(FiveMinFont.ui(15))
                                .foregroundStyle(FiveMinColor.ink)
                        }
                    }

                    DisclosureGroup(isExpanded: $restoreRevealed) {
                        VStack(alignment: .leading, spacing: 12) {
                            TextField(model.t("storageRestorePlaceholder"), text: $restoreCode)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(FiveMinFont.ui(13))
                            Text(model.t("storageRestoreHint"))
                                .font(FiveMinFont.ui(12))
                                .foregroundStyle(FiveMinColor.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            Button {
                                Task {
                                    let (ok, _) = await model.restoreWithCode(restoreCode)
                                    if ok {
                                        restoreCode = ""
                                        backupRevealed = false
                                        restoreRevealed = false
                                    }
                                }
                            } label: {
                                Text(model.t("storageRestoreAction"))
                            }
                            .buttonStyle(PrimaryButtonStyle())
                        }
                        .padding(.vertical, 4)
                    } label: {
                        Text(model.t("storageRestoreLabel"))
                            .font(FiveMinFont.ui(15))
                            .foregroundStyle(FiveMinColor.ink)
                    }
                } header: {
                    Text(model.t("storageSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.t("storageModeHint"))
                        if !model.storageSyncStatus.isEmpty {
                            Text(model.storageSyncStatus)
                        }
                    }
                    .font(FiveMinFont.ui(12))
                    .foregroundStyle(FiveMinColor.muted)
                }

                Section {
                    Button {
                        exportLocalBackup()
                    } label: {
                        HStack {
                            Text(model.t("localBackupExport"))
                                .font(FiveMinFont.ui(15))
                                .foregroundStyle(FiveMinColor.ink)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button {
                        showLocalBackupImporter = true
                    } label: {
                        HStack {
                            Text(model.t("localBackupImport"))
                                .font(FiveMinFont.ui(15))
                                .foregroundStyle(FiveMinColor.ink)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } header: {
                    Text(model.t("localBackupSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.t("localBackupHint"))
                        if !localBackupStatus.isEmpty {
                            Text(localBackupStatus)
                        }
                    }
                    .font(FiveMinFont.ui(12))
                    .foregroundStyle(FiveMinColor.muted)
                }

                Section {
                    NavigationLink {
                        KnowledgeListView()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.t("knowledgeTitle"))
                                .font(FiveMinFont.ui(16, weight: .semibold))
                                .foregroundStyle(FiveMinColor.ink)
                            Text(model.t("knowledgeHint"))
                                .font(FiveMinFont.ui(12))
                                .foregroundStyle(FiveMinColor.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(
                        LinearGradient(
                            colors: [
                                FiveMinColor.brandSoft.opacity(0.55),
                                FiveMinColor.surface,
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                } header: {
                    Text(model.t("knowledgeSection"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                }

                Section {
                    linkRow(model.t("privacyLink")) {
                        openTrusted("https://5min.chat/privacy.html")
                    }
                    linkRow(model.t("termsLink")) {
                        openTrusted("https://5min.chat/terms.html")
                    }
                    linkRow(model.t("aboutLabel")) {
                        openTrusted("https://5min.chat/about.html")
                    }
                    linkRow(model.t("footerDonate")) {
                        openTrusted("https://5min.chat/donate.html")
                    }
                    linkRow(model.t("feedbackLabel")) {
                        sheet = .feedback
                    }
                    linkRow(model.t("beianEntry")) {
                        showBeianAlert = true
                    }
                    versionRow
                } header: {
                    Text(model.t("mineSectionSupport"))
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(
                LinearGradient(
                    colors: [FiveMinColor.bg, FiveMinColor.bg2, FiveMinColor.bgBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .navigationTitle(model.t("tabMine"))
            .navigationBarTitleDisplayMode(.large)
        }
        .onChange(of: overtimeInsight) { _, on in
            model.setShowOvertimeInsight(on)
        }
        .sheet(item: $sheet, onDismiss: { sceneEditor = nil }) { kind in
            sheetContent(kind)
                .presentationDetents(detents(for: kind))
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(FiveMinDimens.radiusSheet)
        }
        .alert(model.t("beianTitle"), isPresented: $showBeianAlert) {
            Button(model.t("confirmLabel"), role: .cancel) {}
        } message: {
            Text(model.t("beianIcp"))
        }
        .alert(model.t("profileAdd"), isPresented: $showProfileAdd) {
            TextField(model.t("profileDefault"), text: $profileNameDraft)
            Button(model.t("cancelLabel"), role: .cancel) {}
            Button(model.t("confirmLabel")) {
                model.addLightProfile(name: profileNameDraft)
            }
        } message: {
            Text(model.t("profileHint"))
        }
        .alert(model.t("storageModeCloud"), isPresented: $showCloudConfirm) {
            Button(model.t("cancelLabel"), role: .cancel) {}
            Button(model.t("confirmLabel")) {
                promptRecoveryOnce = true
                model.setStorageMode(PrefsStore.modeCloud)
            }
        } message: {
            Text(model.t("storageCloudConfirm"))
        }
        .alert(model.t("localBackupImport"), isPresented: $showLocalBackupConfirm) {
            Button(model.t("cancelLabel"), role: .cancel) {
                pendingLocalBackup = nil
            }
            Button(model.t("confirmLabel")) {
                confirmLocalBackupImport()
            }
        } message: {
            Text(model.t("localBackupConfirm"))
        }
        .sheet(isPresented: $showLocalBackupShare, onDismiss: {
            if let url = localBackupShareURL {
                try? FileManager.default.removeItem(at: url)
            }
            localBackupShareURL = nil
        }) {
            if let url = localBackupShareURL {
                LocalBackupShareSheet(url: url)
            }
        }
        .fileImporter(
            isPresented: $showLocalBackupImporter,
            allowedContentTypes: [.json, .data],
            allowsMultipleSelection: false
        ) { result in
            handleLocalBackupImport(result)
        }
        .onChange(of: model.storageSyncStatus) { _, status in
            guard promptRecoveryOnce else { return }
            guard model.storageMode == PrefsStore.modeCloud else { return }
            guard status == model.t("storageSyncOk") else { return }
            promptRecoveryOnce = false
            if !model.recoveryCode().isEmpty {
                backupRevealed = true
            }
        }
    }

    private func exportLocalBackup() {
        do {
            let json = try model.exportLocalBackupJson()
            if json.utf8.count > LocalBackup.maxBackupBytes {
                localBackupStatus = model.t("localBackupFail")
                return
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(LocalBackup.defaultFileName())
            try json.write(to: url, atomically: true, encoding: .utf8)
            localBackupShareURL = url
            showLocalBackupShare = true
            localBackupStatus = model.t("localBackupExportOk")
        } catch {
            localBackupStatus = model.t("localBackupFail")
        }
    }

    private func handleLocalBackupImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure:
            localBackupStatus = model.t("localBackupFail")
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                if data.count > LocalBackup.maxBackupBytes {
                    localBackupStatus = model.t("localBackupInvalid")
                    return
                }
                guard let text = String(data: data, encoding: .utf8),
                      let parsed = LocalBackup.parseBackup(text) else {
                    localBackupStatus = model.t("localBackupInvalid")
                    return
                }
                pendingLocalBackup = parsed
                showLocalBackupConfirm = true
            } catch {
                localBackupStatus = model.t("localBackupFail")
            }
        }
    }

    private func confirmLocalBackupImport() {
        guard let pending = pendingLocalBackup else { return }
        pendingLocalBackup = nil
        if model.applyLocalBackup(pending) {
            overtimeInsight = P0Features.getShowOvertimeInsight()
            localBackupStatus = model.t("localBackupImportOk")
        } else {
            localBackupStatus = model.t("localBackupInvalid")
        }
    }

    private var customScenesValue: String {
        let n = model.customScenes.count
        if n <= 0 { return model.t("customScenesEmpty") }
        return model.t("customScenesCount", ["n": "\(n)"])
    }

    private var standRitualValue: String {
        model.standRitual == P0Features.ritualBasic
            ? model.t("standRitualBasic")
            : model.t("standRitualOff")
    }

    private var nudgeHourValue: String {
        String(format: "%02d:00", model.nudgeHour)
    }

    private var nudgeDaysValue: String {
        switch model.nudgeDays {
        case RetentionFeatures.nudgeDaysWeekdays: return model.t("nudgeDaysWeekdays")
        case RetentionFeatures.nudgeDaysWeekends: return model.t("nudgeDaysWeekends")
        default: return model.t("nudgeDaysEveryday")
        }
    }

    private var alertProfileValue: String {
        switch model.alertProfile {
        case P0Features.profileQuiet: return model.t("alertProfileQuiet")
        case P0Features.profileSilent: return model.t("alertProfileSilent")
        default: return model.t("alertProfileNormal")
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    /// Display-only version row (no update check).
    private var versionRow: some View {
        HStack {
            Text(versionTitle)
                .font(FiveMinFont.ui(15))
                .foregroundStyle(FiveMinColor.ink)
            Spacer(minLength: 8)
            Text(appVersion)
                .font(FiveMinFont.ui(14))
                .foregroundStyle(FiveMinColor.muted)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(model.t("aboutVersion", ["n": appVersion]))
    }

    /// `aboutVersion` is "Version {n}" — strip the placeholder for the left label.
    private var versionTitle: String {
        model.t("aboutVersion", ["n": ""])
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "·•-:："))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func alertBinding(get: @escaping () -> Bool, set: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(get: get, set: set)
    }

    private func alertToggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(FiveMinFont.ui(15))
                .foregroundStyle(FiveMinColor.ink)
        }
        .tint(FiveMinColor.brand)
    }

    private func prefRow(_ title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                    .font(FiveMinFont.ui(15))
                    .foregroundStyle(FiveMinColor.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(value)
                    .font(FiveMinFont.ui(14))
                    .foregroundStyle(FiveMinColor.muted)
                    .lineLimit(1)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(FiveMinFont.ui(13, weight: .semibold))
                    .foregroundStyle(FiveMinColor.muted.opacity(0.55))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func linkRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(FiveMinFont.ui(15))
                    .foregroundStyle(FiveMinColor.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(FiveMinFont.ui(13, weight: .semibold))
                    .foregroundStyle(FiveMinColor.muted.opacity(0.55))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func detents(for kind: MineSheet) -> Set<PresentationDetent> {
        // Long lists (hours / locales / scenes) need `.large`; keep medium as the default peek.
        _ = kind
        return [.medium, .large]
    }

    private func optionRow(title: String, selected: Bool) -> some View {
        HStack {
            Text(title)
                .font(FiveMinFont.ui(15))
                .foregroundStyle(FiveMinColor.ink)
            Spacer()
            if selected {
                Image(systemName: "checkmark")
                    .font(FiveMinFont.ui(15, weight: .semibold))
                    .foregroundStyle(FiveMinColor.brandStrong)
            }
        }
    }

    private func themedPickerList<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        List { content() }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FiveMinColor.bg2)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.t("cancelLabel")) { sheet = nil }
                }
            }
    }

    @ViewBuilder
    private func sheetContent(_ kind: MineSheet) -> some View {
        NavigationStack {
            switch kind {
            case .lang:
                themedPickerList(title: model.t("langLabel")) {
                    ForEach(AppLocales.filter(model.catalog.localeCodes), id: \.self) { code in
                        Button {
                            model.setLocale(code)
                            sheet = nil
                        } label: {
                            optionRow(
                                title: model.catalog.t(code, "nativeName"),
                                selected: code == model.locale
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .sound:
                themedPickerList(title: model.t("ambientLabel")) {
                    ForEach(soundIds, id: \.self) { id in
                        Button {
                            model.setAmbient(id)
                            sheet = nil
                        } label: {
                            optionRow(title: ambientLabel(id), selected: id == model.ambient)
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .storage:
                themedPickerList(title: model.t("storageModeLabel")) {
                    Button {
                        model.setStorageMode(PrefsStore.modeLocal)
                        sheet = nil
                    } label: {
                        optionRow(
                            title: model.t("storageModeLocal"),
                            selected: model.storageMode == PrefsStore.modeLocal
                        )
                    }
                    .buttonStyle(.plain)
                    Button {
                        sheet = nil
                        showCloudConfirm = true
                    } label: {
                        optionRow(
                            title: model.t("storageModeCloud"),
                            selected: model.storageMode == PrefsStore.modeCloud
                        )
                    }
                    .buttonStyle(.plain)
                }
            case .standRitual:
                themedPickerList(title: model.t("standRitualLabel")) {
                    Button {
                        model.setStandRitual(P0Features.ritualOff)
                        sheet = nil
                    } label: {
                        optionRow(
                            title: model.t("standRitualOff"),
                            selected: model.standRitual == P0Features.ritualOff
                        )
                    }
                    .buttonStyle(.plain)
                    Button {
                        model.setStandRitual(P0Features.ritualBasic)
                        sheet = nil
                    } label: {
                        optionRow(
                            title: model.t("standRitualBasic"),
                            selected: model.standRitual == P0Features.ritualBasic
                        )
                    }
                    .buttonStyle(.plain)
                }
            case .alertProfile:
                themedPickerList(title: model.t("alertProfileLabel")) {
                    ForEach(
                        [
                            (P0Features.profileNormal, "alertProfileNormal"),
                            (P0Features.profileQuiet, "alertProfileQuiet"),
                            (P0Features.profileSilent, "alertProfileSilent"),
                        ],
                        id: \.0
                    ) { id, key in
                        Button {
                            model.setAlertProfile(id)
                            sheet = nil
                        } label: {
                            optionRow(title: model.t(key), selected: model.alertProfile == id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .nudgeHour:
                themedPickerList(title: model.t("nudgeHourLabel")) {
                    ForEach(0..<24, id: \.self) { hour in
                        Button {
                            model.setNudgeHour(hour)
                            sheet = nil
                        } label: {
                            optionRow(
                                title: String(format: "%02d:00", hour),
                                selected: hour == model.nudgeHour
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .nudgeDays:
                themedPickerList(title: model.t("nudgeDaysLabel")) {
                    ForEach(
                        [
                            (RetentionFeatures.nudgeDaysEveryday, "nudgeDaysEveryday"),
                            (RetentionFeatures.nudgeDaysWeekdays, "nudgeDaysWeekdays"),
                            (RetentionFeatures.nudgeDaysWeekends, "nudgeDaysWeekends"),
                        ],
                        id: \.0
                    ) { id, key in
                        Button {
                            model.setNudgeDays(id)
                            sheet = nil
                        } label: {
                            optionRow(title: model.t(key), selected: model.nudgeDays == id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .quietStart:
                themedPickerList(title: model.t("focusQuietStart")) {
                    ForEach(0..<24, id: \.self) { hour in
                        Button {
                            model.setFocusQuietStart(hour)
                            sheet = nil
                        } label: {
                            optionRow(
                                title: String(format: "%02d:00", hour),
                                selected: hour == model.focusQuietStart
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .quietEnd:
                themedPickerList(title: model.t("focusQuietEnd")) {
                    ForEach(0..<24, id: \.self) { hour in
                        Button {
                            model.setFocusQuietEnd(hour)
                            sheet = nil
                        } label: {
                            optionRow(
                                title: String(format: "%02d:00", hour),
                                selected: hour == model.focusQuietEnd
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .profiles:
                EmptyView()
            case .customScenes:
                customScenesList
            case .feedback:
                List {
                    Section {
                        Text(model.t("feedbackBody"))
                            .font(FiveMinFont.ui(15))
                            .foregroundStyle(FiveMinColor.ink)
                        Text(model.t("feedbackEmail"))
                            .font(FiveMinFont.ui(15, weight: .medium))
                            .foregroundStyle(FiveMinColor.ink)
                            .textSelection(.enabled)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(FiveMinColor.bg2)
                .navigationTitle(model.t("feedbackLabel"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(model.t("cancelLabel")) { sheet = nil }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(model.t("copyEmailLabel")) { copyFeedbackEmail() }
                            .fontWeight(.semibold)
                    }
                }
            }
        }
    }

    private var customScenesList: some View {
        Group {
            List {
                Section {
                    Text(model.t("scenePackHint"))
                        .font(FiveMinFont.ui(13))
                        .foregroundStyle(FiveMinColor.muted)
                    ForEach(ScenePacks.packs) { pack in
                        Button {
                            model.applyScenePack(pack.id)
                            packAppliedToast = !model.scenePackToast.isEmpty
                        } label: {
                            Text("\(model.t("scenePackApply")) · \(model.t(pack.labelKey))")
                        }
                    }
                } header: {
                    Text(model.t("scenePackSection"))
                        .textCase(nil)
                }

                if model.customScenes.isEmpty {
                    Section {
                        Text(model.t("customScenesEmptyHint"))
                            .foregroundStyle(FiveMinColor.muted)
                        Button(model.t("customSceneAdd")) { openSceneEditor(.add) }
                    }
                } else {
                    ForEach(model.customScenes) { scene in
                        HStack(spacing: 12) {
                            Button {
                                openSceneEditor(.edit(scene))
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(scene.name)
                                        .font(FiveMinFont.ui(15, weight: .medium))
                                        .foregroundStyle(FiveMinColor.ink)
                                    Text("\(scene.min) \(model.t("customUnit"))")
                                        .font(FiveMinFont.ui(13))
                                        .foregroundStyle(FiveMinColor.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                model.queueCustomScene(scene.id)
                                sheet = nil
                                model.selectedTab = 1
                            } label: {
                                Text(model.t("customSceneUse"))
                            }
                            .buttonStyle(CompactBrandButtonStyle())
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { indexSet in
                        let ids = indexSet.map { model.customScenes[$0].id }
                        for id in ids {
                            model.deleteCustomScene(id: id)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FiveMinColor.bg2)
        }
        .background(FiveMinColor.bg2)
        .navigationTitle(model.t("customScenesLabel"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(model.t("cancelLabel")) { sheet = nil }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    openSceneEditor(.add)
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(model.customScenes.count >= CustomScene.maxCount)
                .accessibilityLabel(model.t("customSceneAdd"))
            }
        }
        .navigationDestination(item: $sceneEditor) { editor in
            sceneEditorForm(editor)
        }
        .alert(model.t("scenePackApplied"), isPresented: $packAppliedToast) {
            Button(model.t("cancelLabel"), role: .cancel) {
                model.scenePackToast = ""
            }
        }
    }

    /// Pushed on the custom-scenes NavigationStack (no nested sheet).
    private func sceneEditorForm(_ editor: SceneEditor) -> some View {
        Form {
            Section {
                TextField(model.t("customSceneNamePlaceholder"), text: $editorName)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .font(FiveMinFont.ui(15))
                    .foregroundStyle(FiveMinColor.ink)
            } header: {
                Text(model.t("customSceneNameLabel"))
                    .textCase(nil)
            }

            Section {
                HStack(spacing: FiveMinDimens.controlGap) {
                    Button {
                        nudgeEditor(-1)
                    } label: {
                        Image(systemName: "minus")
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(CompactBrandButtonStyle())
                    .accessibilityLabel("\(model.t("customMinutesLabel")) − 1 \(model.t("customUnit"))")

                    TextField("", text: $editorMinutes)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(FiveMinFont.ui(24, weight: .medium))
                        .foregroundStyle(FiveMinColor.ink)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(model.t("customMinutesLabel"))

                    Button {
                        nudgeEditor(1)
                    } label: {
                        Image(systemName: "plus")
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(CompactBrandButtonStyle())
                    .accessibilityLabel("\(model.t("customMinutesLabel")) + 1 \(model.t("customUnit"))")
                }

                HStack(spacing: 8) {
                    ForEach(quickMins, id: \.self) { m in
                        let selected = (Int(editorMinutes) ?? -1) == m
                        Button("\(m)") {
                            editorMinutes = "\(m)"
                        }
                        .font(FiveMinFont.ui(14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .buttonStyle(ChipToggleButtonStyle(selected: selected))
                        .accessibilityLabel("\(m) \(model.t("customUnit"))")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            } header: {
                Text(model.t("customMinutesLabel"))
                    .textCase(nil)
            }
        }
        .scrollContentBackground(.hidden)
        .background(FiveMinColor.bg2)
        .navigationTitle(editorTitle(editor))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(model.t("cancelLabel")) { sceneEditor = nil }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(model.t("confirmLabel")) { saveSceneEditor(editor) }
                    .fontWeight(.semibold)
                    .foregroundStyle(FiveMinColor.brandStrong)
                    .disabled(CustomScene.normalizedName(editorName).isEmpty)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(model.t("confirmLabel")) {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
            }
        }
    }

    private func editorTitle(_ editor: SceneEditor) -> String {
        switch editor {
        case .add: return model.t("customSceneAdd")
        case .edit: return model.t("customSceneEdit")
        }
    }

    private func openSceneEditor(_ editor: SceneEditor) {
        switch editor {
        case .add:
            editorName = ""
            editorMinutes = "\(model.customMin)"
        case .edit(let scene):
            editorName = scene.name
            editorMinutes = "\(scene.min)"
        }
        sceneEditor = editor
    }

    private func nudgeEditor(_ delta: Int) {
        let cur = Int(editorMinutes) ?? model.customMin
        editorMinutes = "\(CustomScene.clampMinutes(cur + delta))"
    }

    private func saveSceneEditor(_ editor: SceneEditor) {
        let minutes = CustomScene.clampMinutes(Int(editorMinutes) ?? model.customMin)
        let id: String?
        switch editor {
        case .add: id = nil
        case .edit(let scene): id = scene.id
        }
        guard model.upsertCustomScene(id: id, name: editorName, minutes: minutes) != nil else { return }
        sceneEditor = nil
    }

    private func ambientLabel(_ id: String) -> String {
        switch id {
        case "rain": return model.t("ambientRain")
        case "waves": return model.t("ambientWaves")
        case "clock": return model.t("ambientClock")
        default: return model.t("ambientOff")
        }
    }

    private func copyFeedbackEmail() {
        UIPasteboard.general.string = model.t("feedbackEmail")
        sheet = nil
    }

    private func openTrusted(_ string: String) {
        guard let url = TrustedURL.parse(string) else { return }
        openURL(url)
    }
}

private struct LocalBackupShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
