import SwiftUI
import UIKit

private let historyFilterAll = "__all__"

struct RecordsView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.displayScale) private var displayScale
    @State private var rows: [HistoryItem] = []
    @State private var allRows: [HistoryItem] = []
    @State private var periodCount = 0
    @State private var periodMins = 0
    @State private var streakDays = 0
    @State private var canRecover = false
    @State private var milestoneHit = 0
    @State private var nextMilestone: Int?
    @State private var weekInsight = RetentionFeatures.WeekInsight(
        thisCount: 0, lastCount: 0, thisMins: 0, lastMins: 0, delta: 0
    )
    @State private var filterSceneId = historyFilterAll
    @State private var sceneFilterOptions: [(id: String, label: String)] = []
    @State private var pendingDeleteId: Int64?
    @State private var showClearConfirm = false
    @State private var showOvertimeInsight = P0Features.getShowOvertimeInsight()
    @State private var shareText = ""
    @State private var shareSheetItems: [Any] = []
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(alignment: .bottom, spacing: 0) {
                        statMetric(title: model.t("weekStatsCountLabel"), value: "\(periodCount)", unit: nil)
                        Rectangle()
                            .fill(FiveMinColor.recordsAccent.opacity(0.18))
                            .frame(width: PlatformDisplay.hairline(scale: displayScale))
                            .frame(maxHeight: .infinity)
                            .padding(.vertical, FiveMinDimens.spaceSm)
                        statMetric(title: model.t("weekStatsMinsLabel"), value: "\(periodMins)", unit: model.t("customUnit"))
                        Rectangle()
                            .fill(FiveMinColor.recordsAccent.opacity(0.18))
                            .frame(width: PlatformDisplay.hairline(scale: displayScale))
                            .frame(maxHeight: .infinity)
                            .padding(.vertical, FiveMinDimens.spaceSm)
                        statMetric(
                            title: model.t("streakLabel"),
                            value: streakDays > 0 ? "\(streakDays)" : "—",
                            unit: nil
                        )
                    }
                    .listRowInsets(EdgeInsets(
                        top: FiveMinDimens.spaceSm,
                        leading: FiveMinDimens.padBody,
                        bottom: FiveMinDimens.spaceSm,
                        trailing: FiveMinDimens.padBody
                    ))
                    .listRowBackground(FiveMinColor.recordsStatWash)
                    .listRowSeparator(.hidden)
                } header: {
                    sectionHeader(model.t("weekStatsLabel"))
                } footer: {
                    streakFooter
                }

                Section {
                    insightBody {
                        insightKicker(model.t("weekInsightTitle"), tone: .brand)
                        Text(weekInsightLineText)
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: weekInsightHasData ? .semibold : .medium))
                            .foregroundStyle(weekInsightHasData ? FiveMinColor.ink : FiveMinColor.text)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .listRowInsets(EdgeInsets(
                        top: FiveMinDimens.spaceSm,
                        leading: FiveMinDimens.padBody,
                        bottom: FiveMinDimens.spaceSm,
                        trailing: FiveMinDimens.padBody
                    ))
                    .listRowBackground(insightFill(tone: .brand, isEmpty: !weekInsightHasData))
                    .listRowSeparator(.hidden)

                    if showOvertimeInsight {
                        insightBody {
                            insightKicker(model.t("overtimeInsightTitle"), tone: .warn)
                            Text(overtimeLineText)
                                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: overtimeStats.count > 0 ? .semibold : .medium))
                                .foregroundStyle(overtimeStats.count > 0 ? FiveMinColor.ink : FiveMinColor.text)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(overtimeNoteText)
                                .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                                .foregroundStyle(FiveMinColor.text)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .listRowInsets(EdgeInsets(
                            top: FiveMinDimens.spaceSm,
                            leading: FiveMinDimens.padBody,
                            bottom: FiveMinDimens.spaceSm,
                            trailing: FiveMinDimens.padBody
                        ))
                        .listRowBackground(insightFill(tone: .warn, isEmpty: overtimeStats.count <= 0))
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    sectionHeader(model.t("recordsInsightsSection"))
                }

                Section {
                    Picker(model.t("historyFilterLabel"), selection: $filterSceneId) {
                        Text(model.t("historyFilterAll")).tag(historyFilterAll)
                        ForEach(sceneFilterOptions, id: \.id) { opt in
                            Text(opt.label).tag(opt.id)
                        }
                    }
                    .tint(FiveMinColor.recordsAccent)
                    .listRowBackground(FiveMinColor.surface)

                    if rows.isEmpty {
                        Text(model.t("historyEmpty"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.text)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, FiveMinDimens.padBody)
                            .listRowBackground(FiveMinColor.surface)
                    } else {
                        ForEach(rows) { item in
                            historyRow(item)
                                .listRowBackground(FiveMinColor.surface)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        pendingDeleteId = item.id
                                    } label: {
                                        Label(model.t("historyDelete"), systemImage: "trash")
                                    }
                                    .tint(FiveMinColor.danger)
                                }
                        }

                        Button(role: .destructive) {
                            showClearConfirm = true
                        } label: {
                            Text(model.t("historyClear"))
                                .font(FiveMinFont.ui(15, weight: .medium))
                                .foregroundStyle(FiveMinColor.danger)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                        }
                        .tint(FiveMinColor.danger)
                        .listRowBackground(FiveMinColor.surface)
                    }
                } header: {
                    sectionHeader(model.t("historyLabel"))
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(
                LinearGradient(
                    colors: [
                        FiveMinColor.recordsBg,
                        FiveMinColor.recordsBgMid,
                        FiveMinColor.recordsBgBottom,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
            .navigationTitle(model.t("tabRecords"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        presentWeeklyShare()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel(model.t("weeklyShareCard"))
                    .tint(FiveMinColor.recordsAccent)
                    .disabled(shareText.isEmpty && periodCount <= 0)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            presentCsvExport()
                        } label: {
                            Label(model.t("exportLabel"), systemImage: "square.and.arrow.down")
                        }
                        Toggle(model.t("prefOvertimeInsight"), isOn: $showOvertimeInsight)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel(model.t("settingsLabel"))
                    .tint(FiveMinColor.recordsAccent)
                }
            }
        }
        .sheet(isPresented: $showShareSheet) {
            RecordsShareSheet(items: shareSheetItems)
        }
        .task(id: model.recordsEpoch) { reload() }
        .onChange(of: model.locale) { _, _ in reload() }
        .onChange(of: filterSceneId) { _, _ in reloadRows() }
        .onChange(of: showOvertimeInsight) { _, on in
            guard P0Features.getShowOvertimeInsight() != on else { return }
            model.setShowOvertimeInsight(on)
        }
        .alert(model.t("historyDeleteConfirm"), isPresented: deleteConfirmBinding) {
            Button(model.t("cancelLabel"), role: .cancel) {
                pendingDeleteId = nil
            }
            Button(model.t("historyDelete"), role: .destructive) {
                if let id = pendingDeleteId {
                    model.deleteHistorySession(id: id)
                }
                pendingDeleteId = nil
                reload()
            }
        }
        .alert(model.t("historyClearConfirm"), isPresented: $showClearConfirm) {
            Button(model.t("cancelLabel"), role: .cancel) {}
            Button(model.t("historyClear"), role: .destructive) {
                model.clearAllHistory()
                filterSceneId = historyFilterAll
                reload()
            }
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
            .foregroundStyle(FiveMinColor.muted)
            .textCase(nil)
    }

    private var deleteConfirmBinding: Binding<Bool> {
        Binding(
            get: { pendingDeleteId != nil },
            set: { if !$0 { pendingDeleteId = nil } }
        )
    }

    private func statMetric(title: String, value: String, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceTiny) {
            Text(title)
                .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                .foregroundStyle(FiveMinColor.text)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 16, alignment: .topLeading)
            HStack(alignment: .firstTextBaseline, spacing: FiveMinDimens.spaceTiny) {
                Text(value)
                    .font(FiveMinFont.ui(FiveMinDimens.fsDisplay, weight: .semibold))
                    .foregroundStyle(FiveMinColor.recordsFigure)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let unit {
                    Text(unit)
                        .font(FiveMinFont.ui(13, weight: .medium))
                        .foregroundStyle(FiveMinColor.recordsAccent)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .bottomLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, FiveMinDimens.spaceTiny)
    }

    private var streakFooter: some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceTiny) {
            if streakDays > 0 {
                Text(
                    milestoneHit > 0 && streakDays == milestoneHit
                        ? model.t("streakMilestoneHit", ["n": "\(streakDays)"])
                        : model.t("streakDays", ["n": "\(streakDays)"])
                )
                .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                .foregroundStyle(FiveMinColor.recordsAccent)
                if let next = nextMilestone, streakDays != milestoneHit {
                    Text(model.t("streakMilestoneNext", ["n": "\(next)"]))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                        .foregroundStyle(FiveMinColor.text)
                }
                if canRecover {
                    Text(model.t("streakRecoverHint"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                        .foregroundStyle(FiveMinColor.text)
                }
            } else if canRecover {
                Text(model.t("streakRecoverHint"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                    .foregroundStyle(FiveMinColor.recordsAccent)
            } else {
                Text(model.t("streakNone"))
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                    .foregroundStyle(FiveMinColor.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var weekInsightHasData: Bool {
        weekInsight.thisCount > 0 || weekInsight.lastCount > 0
    }

    private var weekInsightLineText: String {
        guard weekInsightHasData else { return model.t("weekInsightEmpty") }
        let base = model.t("weekInsightLine", [
            "this": "\(weekInsight.thisCount)",
            "last": "\(weekInsight.lastCount)",
        ])
        let delta: String
        if weekInsight.delta > 0 {
            delta = " · \(model.t("weekInsightUp", ["n": "\(weekInsight.delta)"]))"
        } else if weekInsight.delta < 0 {
            delta = " · \(model.t("weekInsightDown", ["n": "\(-weekInsight.delta)"]))"
        } else if weekInsight.lastCount > 0 {
            delta = " · \(model.t("weekInsightFlat"))"
        } else {
            delta = ""
        }
        return base + delta
    }

    private var overtimeStats: P0Features.OvertimeStats {
        P0Features.readOvertimeStats()
    }

    private var overtimeLineText: String {
        let stats = overtimeStats
        if stats.count > 0 {
            return model.t("overtimeInsightLine", [
                "count": "\(stats.count)",
                "mins": "\(P0Features.insightMinutes(stats.ms))",
            ])
        }
        return model.t("overtimeInsightEmpty")
    }

    private var overtimeNoteText: String {
        overtimeStats.count > 0
            ? model.t("overtimeInsightTip")
            : model.t("overtimeInsightHint")
    }

    private enum InsightTone {
        case brand, warn
    }

    private func insightFill(tone: InsightTone, isEmpty: Bool) -> Color {
        switch tone {
        case .brand:
            return FiveMinColor.recordsInsightWash.opacity(isEmpty ? 0.72 : 1)
        case .warn:
            return FiveMinColor.recordsWarnWash.opacity(isEmpty ? 0.7 : 1)
        }
    }

    private func insightKicker(_ text: String, tone: InsightTone) -> some View {
        Text(text)
            .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
            .foregroundStyle(tone == .warn ? FiveMinColor.recordsWarnAccent : FiveMinColor.recordsAccent)
            .kerning(0.3)
    }

    private func insightBody<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func historyRow(_ item: HistoryItem) -> some View {
        let scene = sceneName(item.sceneId)
        return HStack(alignment: .center, spacing: FiveMinDimens.spaceSm) {
            VStack(alignment: .leading, spacing: FiveMinDimens.spaceTiny) {
                Text(scene)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .medium))
                    .foregroundStyle(FiveMinColor.ink)
                Text(formatDateTime(item.at))
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                    .foregroundStyle(FiveMinColor.muted)
            }
            Spacer(minLength: FiveMinDimens.spaceXs)
            Text(model.t("minutes", ["n": "\(item.minutes)"]))
                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .semibold))
                .foregroundStyle(FiveMinColor.recordsFigure)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: FiveMinDimens.tap)
        .padding(.vertical, FiveMinDimens.spaceXs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(model.t("historySceneLine", ["scene": scene])), \(model.t("historyDurationLine", ["n": "\(item.minutes)"])), \(model.t("historyTimeLine", ["time": formatDateTime(item.at)]))"
        )
        .contextMenu {
            Button(role: .destructive) {
                pendingDeleteId = item.id
            } label: {
                Label(model.t("historyDelete"), systemImage: "trash")
            }
        }
    }

    private func sceneName(_ sceneId: String) -> String {
        model.sceneTitle(for: sceneId) ?? model.t("historySceneDefault")
    }

    private func formatDateTime(_ at: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(at) / 1000.0)
        let f = DateFormatter()
        f.locale = Locale(identifier: model.locale)
        f.timeZone = .current
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: date)
    }

    private func reload() {
        let all = HistoryStore.shared.getHistory()
        var seen = Set<String>()
        var options: [(id: String, label: String)] = []
        for item in all {
            let sid = item.sceneId
            guard !sid.isEmpty, !seen.contains(sid) else { continue }
            seen.insert(sid)
            let label = sceneName(sid)
            options.append((id: sid, label: label))
        }
        options.sort { $0.label.localizedCompare($1.label) == .orderedAscending }
        sceneFilterOptions = options
        if filterSceneId != historyFilterAll, !options.contains(where: { $0.id == filterSceneId }) {
            filterSceneId = historyFilterAll
        }
        periodCount = all.count
        periodMins = all.reduce(0) { $0 + $1.minutes }
        streakDays = HistoryStore.shared.streakDays(from: all)
        canRecover = RetentionFeatures.canRecoverStreakToday(all)
        milestoneHit = RetentionFeatures.milestoneForStreak(streakDays)
        nextMilestone = RetentionFeatures.nextMilestone(streakDays)
        weekInsight = RetentionFeatures.weekInsight(all)
        let prefInsight = P0Features.getShowOvertimeInsight()
        if showOvertimeInsight != prefInsight {
            showOvertimeInsight = prefInsight
        }
        allRows = all
        applySceneFilter()
        // Lightweight copy only — PNG/CSV built on share/export tap.
        shareText = model.t("shareText", [
            "count": "\(periodCount)",
            "mins": "\(periodMins)",
            "streak": "\(streakDays)",
        ])
    }

    private func reloadRows() {
        applySceneFilter()
    }

    private func applySceneFilter() {
        if filterSceneId == historyFilterAll {
            rows = allRows
        } else {
            rows = allRows.filter { $0.sceneId == filterSceneId }
        }
    }

    private func presentWeeklyShare() {
        let text = shareText.isEmpty
            ? model.t("shareText", [
                "count": "\(periodCount)",
                "mins": "\(periodMins)",
                "streak": "\(streakDays)",
            ])
            : shareText
        if let url = WeeklyShareCard.writeTempPNG(
            brand: "5min.chat",
            title: model.t("weeklyShareCard"),
            lines: [
                text,
                model.t("weekInsightLine", [
                    "this": "\(weekInsight.thisCount)",
                    "last": "\(weekInsight.lastCount)",
                ]),
                model.t("streakDays", ["n": "\(streakDays)"]),
            ]
        ) {
            shareSheetItems = [url, text]
        } else {
            shareSheetItems = [text]
        }
        showShareSheet = true
    }

    private func presentCsvExport() {
        let csv = HistoryStore.shared.exportHistoryCsv(headerLine: model.t("exportCsvHeader")) { row in
            model.sceneTitle(for: row.sceneId.isEmpty ? nil : row.sceneId) ?? model.t("historySceneDefault")
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("5min-history.csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            shareSheetItems = [url]
            showShareSheet = true
        } catch {
            // Fall back to plain summary if temp write fails.
            shareSheetItems = [shareText]
            showShareSheet = !shareText.isEmpty
        }
    }
}

private struct RecordsShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
