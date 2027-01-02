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
    @State private var localBackupShareURL: URL?
    @State private var showLocalBackupShare = false
    @State private var showLocalBackupImporter = false
    @State private var pendingLocalBackup: [String: Any]?
    @State private var showLocalBackupConfirm = false
    @State private var localBackupStatus = ""
    @State private var showFinishAlarmDenied = false

    private enum MineSheet: String, Identifiable {
        case lang, sound, storage, customScenes, feedback, standRitual, alertProfile, nudgeHour, nudgeDays
        case quietStart, quietEnd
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
                // Product IA: Preferences → Reminders → Data → Profiles → Support
                sectionPrefs
                sectionReminders
                sectionData
                sectionProfiles
                sectionSupport
            }
            .fiveMinGroupedList()
            .navigationTitle(model.t("tabMine"))
            .navigationBarTitleDisplayMode(.large)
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
        .alert(model.t("scenePackApplied"), isPresented: $packAppliedToast) {
            Button(model.t("confirmLabel"), role: .cancel) {
                model.scenePackToast = ""
            }
        }
        .alert(model.t("prefFinishAlarmDeniedTitle"), isPresented: $showFinishAlarmDenied) {
            Button(model.t("cancelLabel"), role: .cancel) {
                model.finishAlarmPermissionDenied = false
            }
            Button(model.t("prefFinishAlarmOpenSettings")) {
                model.finishAlarmPermissionDenied = false
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
        } message: {
            Text(model.t("prefFinishAlarmDeniedBody"))
        }
        .onChange(of: model.finishAlarmPermissionDenied) { _, denied in
            if denied { showFinishAlarmDenied = true }
        }
        .onAppear {
            model.refreshFinishAlarmAuthorization()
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
            localBackupStatus = model.t("localBackupImportOk")
        } else {
            localBackupStatus = model.t("localBackupInvalid")
        }
    }

    // MARK: - Sections (product order)

    private var sectionPrefs: some View {
        Section {
            NavigationLink {
                KnowledgeListView()
            } label: {
                Text(model.t("knowledgeTitle"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .foregroundStyle(FiveMinColor.ink)
                    .fiveMinListRow()
            }
            prefRow(model.t("langLabel"), value: model.catalog.t(model.locale, "nativeName")) {
                sheet = .lang
            }
            prefRow(model.t("ambientLabel"), value: ambientLabel(model.ambient)) {
                sheet = .sound
            }
            prefRow(model.t("customScenesLabel"), value: customScenesValue) {
                sheet = .customScenes
            }
            prefRow(model.t("standRitualLabel"), value: standRitualValue) {
                sheet = .standRitual
            }
        } header: {
            Text(model.t("mineSectionPrefs"))
        }
    }

    private var sectionReminders: some View {
        Section {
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
            if FinishAlarmService.isSupported {
                alertToggleRow(model.t("prefFinishAlarm"), isOn: alertBinding(
                    get: { model.finishAlarmKit },
                    set: { model.setFinishAlarmKit($0) }
                ))
            }
            alertToggleRow(model.t("liveViewShowScene"), isOn: alertBinding(
                get: { model.showSceneOnSurfaces },
                set: { model.setShowSceneOnSurfaces($0) }
            ))
            prefRow(model.t("alertProfileLabel"), value: alertProfileValue) {
                sheet = .alertProfile
            }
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
            Text(model.t("mineSectionReminders"))
        } footer: {
            if FinishAlarmService.isSupported {
                Text(model.t("prefFinishAlarmHint"))
            }
        }
    }

    private var sectionProfiles: some View {
        Section {
            ForEach(model.profiles) { profile in
                Button {
                    model.switchLightProfile(id: profile.id)
                } label: {
                    HStack {
                        Text(profile.name)
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.ink)
                            .lineLimit(1)
                        Spacer()
                        if profile.id == model.activeProfileId {
                            Image(systemName: "checkmark")
                                .foregroundStyle(FiveMinColor.brand)
                        } else {
                            Text(model.t("profileSwitch"))
                                .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                                .foregroundStyle(FiveMinColor.muted)
                        }
                    }
                    .fiveMinListRow()
                }
            }
            if model.profiles.isEmpty {
                Text(model.t("profileDefault"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .foregroundStyle(FiveMinColor.muted)
                    .fiveMinListRow()
            }
            Button {
                profileNameDraft = ""
                showProfileAdd = true
            } label: {
                Text(model.t("profileAdd"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .fiveMinListRow()
            }
            .disabled(model.profiles.count >= PrefsStore.maxProfiles)
        } header: {
            Text(model.t("profileSection"))
        }
    }

    private var sectionData: some View {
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
                    VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
                        Text(model.recoveryCode())
                            .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                            .monospaced()
                            .foregroundStyle(FiveMinColor.ink)
                            .textSelection(.enabled)
                            .lineSpacing(4)
                        Button {
                            UIPasteboard.general.string = model.recoveryCode()
                        } label: {
                            Text(model.t("storageBackupCopy"))
                                .frame(maxWidth: .infinity)
                        }
                        .fiveMinProminentButton()
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, FiveMinDimens.spaceTiny)
                } label: {
                    Text(model.t("storageBackupShow"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                        .foregroundStyle(FiveMinColor.ink)
                        .fiveMinListRow()
                }
            }

            if model.storageMode == PrefsStore.modeCloud {
                DisclosureGroup(isExpanded: $restoreRevealed) {
                    VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
                        TextField(model.t("storageRestorePlaceholder"), text: $restoreCode)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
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
                                .frame(maxWidth: .infinity)
                        }
                        .fiveMinProminentButton()
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.vertical, FiveMinDimens.spaceTiny)
                } label: {
                    Text(model.t("storageRestoreLabel"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                        .foregroundStyle(FiveMinColor.ink)
                        .fiveMinListRow()
                }
            }

            Button {
                exportLocalBackup()
            } label: {
                HStack {
                    Text(model.t("localBackupExport"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                        .foregroundStyle(FiveMinColor.ink)
                    Spacer()
                }
                .fiveMinListRow()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                showLocalBackupImporter = true
            } label: {
                HStack {
                    Text(model.t("localBackupImport"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                        .foregroundStyle(FiveMinColor.ink)
                    Spacer()
                }
                .fiveMinListRow()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text(model.t("mineSectionData"))
        } footer: {
            if !model.storageSyncStatus.isEmpty || !localBackupStatus.isEmpty {
                VStack(alignment: .leading, spacing: FiveMinDimens.spaceTiny) {
                    if !model.storageSyncStatus.isEmpty {
                        Text(model.storageSyncStatus)
                    }
                    if !localBackupStatus.isEmpty {
                        Text(localBackupStatus)
                    }
                }
                .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                .foregroundStyle(FiveMinColor.muted)
            }
        }
    }

    private var sectionSupport: some View {
        Section {
            linkRow(model.t("footerDonate")) {
                openTrusted("https://5min.chat/donate.html")
            }
            linkRow(model.t("feedbackLabel")) {
                sheet = .feedback
            }
            linkRow(model.t("aboutLabel")) {
                openTrusted("https://5min.chat/about.html")
            }
            linkRow(model.t("privacyLink")) {
                openTrusted("https://5min.chat/privacy.html")
            }
            linkRow(model.t("termsLink")) {
                openTrusted("https://5min.chat/terms.html")
            }
            linkRow(model.t("beianEntry")) {
                showBeianAlert = true
            }
            versionRow
        } header: {
            Text(model.t("mineSectionSupport"))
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
                .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                .foregroundStyle(FiveMinColor.ink)
            Spacer(minLength: FiveMinDimens.spaceXs)
            Text(appVersion)
                .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                .foregroundStyle(FiveMinColor.muted)
                .lineLimit(1)
        }
        .fiveMinListRow()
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
                .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                .foregroundStyle(FiveMinColor.ink)
        }
        .tint(FiveMinColor.brand)
        .fiveMinListRow()
    }

    private func prefRow(_ title: String, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: FiveMinDimens.spaceXs) {
                Text(title)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .foregroundStyle(FiveMinColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(value)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .foregroundStyle(FiveMinColor.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(FiveMinColor.faint)
            }
            .fiveMinListRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func linkRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                    .foregroundStyle(FiveMinColor.ink)
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(FiveMinColor.faint)
            }
            .fiveMinListRow()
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
                .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                .foregroundStyle(FiveMinColor.ink)
            Spacer()
            if selected {
                Image(systemName: "checkmark")
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .semibold))
                    .foregroundStyle(FiveMinColor.brandStrong)
            }
        }
        .fiveMinListRow()
    }

    private func themedPickerList<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        List { content() }
            .fiveMinGroupedList()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.t("closeLabel")) { sheet = nil }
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
            case .customScenes:
                customScenesList
            case .feedback:
                List {
                    Section {
                        Text(model.t("feedbackBody"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.text)
                            .lineSpacing(4)
                        Text(model.t("feedbackEmail"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .medium))
                            .foregroundStyle(FiveMinColor.ink)
                            .textSelection(.enabled)
                    }
                }
                .fiveMinGroupedList()
                .navigationTitle(model.t("feedbackLabel"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(model.t("closeLabel")) { sheet = nil }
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
                    ForEach(ScenePacks.packs) { pack in
                        Button {
                            model.applyScenePack(pack.id)
                            packAppliedToast = !model.scenePackToast.isEmpty
                        } label: {
                            Text("\(model.t("scenePackApply")) · \(model.t(pack.labelKey))")
                                .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                                .foregroundStyle(FiveMinColor.ink)
                                .fiveMinListRow()
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(model.t("scenePackSection"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
                        .foregroundStyle(FiveMinColor.muted)
                        .textCase(nil)
                } footer: {
                    Text(model.t("scenePackHint"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                        .foregroundStyle(FiveMinColor.muted)
                        .lineSpacing(3)
                }

                if model.customScenes.isEmpty {
                    Section {
                        Text(model.t("customScenesEmptyHint"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.text)
                            .lineSpacing(3)
                        Button(model.t("customSceneAdd")) { openSceneEditor(.add) }
                    }
                } else {
                    ForEach(model.customScenes) { scene in
                        HStack(spacing: FiveMinDimens.spaceXs) {
                            Button {
                                openSceneEditor(.edit(scene))
                            } label: {
                                VStack(alignment: .leading, spacing: FiveMinDimens.spaceTiny) {
                                    Text(scene.name)
                                        .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .medium))
                                        .foregroundStyle(FiveMinColor.ink)
                                    Text("\(scene.min) \(model.t("customUnit"))")
                                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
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
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(FiveMinColor.brand)
                        }
                        .fiveMinListRow()
                    }
                    .onDelete { indexSet in
                        let ids = indexSet.map { model.customScenes[$0].id }
                        for id in ids {
                            model.deleteCustomScene(id: id)
                        }
                    }
                }
            }
            .fiveMinGroupedList()
        }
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
    }

    /// Pushed on the custom-scenes NavigationStack (no nested sheet).
    private func sceneEditorForm(_ editor: SceneEditor) -> some View {
        Form {
            Section {
                TextField(model.t("customSceneNamePlaceholder"), text: $editorName)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi))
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
                            .frame(width: FiveMinDimens.rowH, height: FiveMinDimens.rowH)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(FiveMinColor.brand)
                    .accessibilityLabel("\(model.t("customMinutesLabel")) − 1 \(model.t("customUnit"))")

                    TextField("", text: $editorMinutes)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(FiveMinFont.ui(FiveMinDimens.fsDisplay, weight: .medium))
                        .foregroundStyle(FiveMinColor.ink)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(model.t("customMinutesLabel"))

                    Button {
                        nudgeEditor(1)
                    } label: {
                        Image(systemName: "plus")
                            .frame(width: FiveMinDimens.rowH, height: FiveMinDimens.rowH)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(FiveMinColor.brand)
                    .accessibilityLabel("\(model.t("customMinutesLabel")) + 1 \(model.t("customUnit"))")
                }

                HStack(spacing: FiveMinDimens.controlGap) {
                    ForEach(quickMins, id: \.self) { m in
                        let selected = (Int(editorMinutes) ?? -1) == m
                        Button("\(m)") {
                            editorMinutes = "\(m)"
                        }
                        .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.bordered)
                        .tint(selected ? FiveMinColor.brand : Color.secondary)
                        .accessibilityLabel("\(m) \(model.t("customUnit"))")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            } header: {
                Text(model.t("customMinutesLabel"))
                    .textCase(nil)
            }
        }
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
            #if os(iOS)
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
            #endif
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
