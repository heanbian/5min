import SwiftUI
import UIKit

private struct TipSlug: Identifiable, Hashable {
    let id: String
    init(_ id: String) { self.id = id }
}

struct TimerView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ScaledMetric(relativeTo: .body) private var topChromeNudge: CGFloat = 148
    private var pageInset: CGFloat {
        #if os(visionOS)
        28
        #else
        FiveMinDimens.pageInset(horizontalSizeClass)
        #endif
    }
    @State private var showScenes = false
    @State private var dailyTipSlug: String?

    var body: some View {
        let isRTL = PlatformDisplay.isRTL(locale: model.locale)
        NavigationStack {
        GeometryReader { geo in
            let wide = shouldUseWideLayout(size: geo.size)
            let outer = shouldUseOuterCompact(size: geo.size)
            let cover = shouldUseCoverLayout(size: geo.size)
            let dial = dialSize(for: geo.size, wide: wide, cover: cover)

            ZStack {
                FiveMinColor.bg

                Group {
                    if wide {
                        wideContent(dial: dial, size: geo.size)
                    } else if outer {
                        outerCompactContent(size: geo.size)
                    } else {
                        compactContent(dial: dial, size: geo.size, cover: cover)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(FiveMinColor.bg.ignoresSafeArea())
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
        .navigationTitle(model.brandTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    model.cycleAmbient()
                } label: {
                    Image(systemName: model.ambient == "off" ? "speaker.slash.fill" : "speaker.wave.2.fill")
                }
                .accessibilityLabel(model.t("ambientLabel"))
                .accessibilityValue(ambientAccessibilityValue)
            }
        }
        .sheet(isPresented: $showScenes) {
            ScenePickerView()
                .environment(model)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(FiveMinDimens.radiusSheet)
        }
        .sheet(item: Binding(
            get: { dailyTipSlug.map { TipSlug($0) } },
            set: { dailyTipSlug = $0?.id }
        )) { tip in
            NavigationStack {
                KnowledgeDetailView(slug: tip.id)
                    .environment(model)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(model.t("closeLabel")) { dailyTipSlug = nil }
                        }
                    }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(FiveMinDimens.radiusSheet)
        }
        .sheet(isPresented: ritualPresented) {
            ritualSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(FiveMinDimens.radiusSheet)
        }
        .alert(
            model.milestoneToastN.map { model.t("milestoneToast", ["n": "\($0)"]) } ?? "",
            isPresented: milestoneAlertBinding
        ) {
            Button(model.t("confirmLabel"), role: .cancel) {
                model.dismissMilestoneToast()
            }
        }
        .onAppear {
            model.refreshInAppNudge()
        }
        }
    }

    private var milestoneAlertBinding: Binding<Bool> {
        Binding(
            get: { model.milestoneToastN != nil },
            set: { if !$0 { model.dismissMilestoneToast() } }
        )
    }

    private var inAppNudgeBanner: some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceXs) {
            Text(model.t("nudgeBannerTitle"))
                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .semibold))
                .foregroundStyle(FiveMinColor.ink)
            Text(model.t("nudgeBannerBody"))
                .font(FiveMinFont.ui(FiveMinDimens.fsCaption))
                .foregroundStyle(FiveMinColor.text)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(3)
            HStack(spacing: FiveMinDimens.spaceSm) {
                Button {
                    model.dismissInAppNudge()
                    if !model.running {
                        model.toggleStart()
                    }
                } label: {
                    Text(model.t("nudgeBannerAction"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
                        .foregroundStyle(FiveMinColor.brandStrong)
                        .frame(minHeight: FiveMinDimens.tap)
                }
                .buttonStyle(.plain)
                Button {
                    model.dismissInAppNudge()
                } label: {
                    Text(model.t("nudgeBannerDismiss"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .frame(minHeight: FiveMinDimens.tap)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, FiveMinDimens.padBody)
        .padding(.vertical, FiveMinDimens.spaceSm)
        .background(
            RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous)
                .fill(FiveMinColor.brandSoft)
        )
        .accessibilityElement(children: .combine)
    }

    private var ritualPresented: Binding<Bool> {
        Binding(
            get: { model.showRitual },
            set: { if !$0 { model.dismissRitual() } }
        )
    }

    private var ritualSheet: some View {
        RitualSheetView()
            .environment(model)
    }

    /// Prefer scene / window bounds over device idiom — required for iPhone Duo resize.
    private func shouldUseWideLayout(size: CGSize) -> Bool {
        if horizontalSizeClass == .regular { return true }
        // Unfolded / landscape / Split View: wider than tall with enough room for two columns.
        return size.width > size.height && size.width >= 560
    }

    /// iPhone Duo outer / very short compact window: one-tap start without the full home stack.
    /// Navigation and tab chrome already shrink the GeometryReader, so keep the cap below a
    /// standard iPhone portrait content height (~680pt) or the full home stack disappears.
    private func shouldUseOuterCompact(size: CGSize) -> Bool {
        !shouldUseWideLayout(size: size) && size.width <= 560 && size.height <= 560
    }

    /// Duo cover is taller than the one-tap compact cap, but its portrait ratio is
    /// squarer than a standard iPhone, so the full home stack needs a tighter dial.
    private func shouldUseCoverLayout(size: CGSize) -> Bool {
        guard !shouldUseWideLayout(size: size), !shouldUseOuterCompact(size: size) else { return false }
        let ratio = size.height / max(size.width, 1)
        return size.width <= 520 && ratio < 1.72
    }

    private func outerCompactContent(size: CGSize) -> some View {
        let dial = min(size.width * 0.618, size.height * 0.42, 220)
        let stroke = dial * FiveMinDimens.dialStrokeRatio
        let ringColor: Color = {
            switch model.phase {
            case .warn: return FiveMinColor.warn
            case .done: return FiveMinColor.danger
            default: return FiveMinColor.brand
            }
        }()
        let timeColor: Color = {
            switch model.phase {
            case .warn: return FiveMinColor.warn
            case .done: return FiveMinColor.danger
            default: return FiveMinColor.ink
            }
        }()
        return VStack(spacing: FiveMinDimens.spaceMd) {
            Text(model.t("liveViewBrandSafe"))
                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .semibold))
                .foregroundStyle(FiveMinColor.text)
            ZStack {
                Circle()
                    .stroke(FiveMinColor.ring, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                Circle()
                    .trim(from: 0, to: model.inOvertime ? 1 : model.progress)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                DigitalWatchTime(
                    text: model.dialTimeText,
                    color: timeColor,
                    blinking: model.running
                )
                .frame(width: dial * 0.64)
            }
            .frame(width: dial, height: dial)
            Text(model.statusText)
                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .medium))
                .foregroundStyle(model.phase == .done || model.phase == .warn ? timeColor : FiveMinColor.text)
            Button {
                model.toggleStart()
            } label: {
                Text(model.startLabel)
                    .frame(maxWidth: .infinity)
            }
            .fiveMinProminentButton()
            .frame(maxWidth: min(280, size.width - pageInset * 2))
            if model.canReset {
                Button {
                    model.reset()
                } label: {
                    Text(model.t("reset"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SecondaryButtonStyle(enabled: true))
                .frame(maxWidth: min(280, size.width - pageInset * 2))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, pageInset)
    }

    private func dialSize(for size: CGSize, wide: Bool, cover: Bool = false) -> CGFloat {
        if wide {
            #if os(visionOS)
            let side = min(size.height * 0.52, size.width * 0.34, 300)
            return max(220, side)
            #else
            let side = min(size.height * 0.68, size.width * 0.46, 360)
            return max(200, side)
            #endif
        }
        if cover {
            let side = min(size.width * 0.52, size.height * 0.34, 220)
            return max(148, side)
        }
        let phiDial = min(size.width * 0.618, FiveMinDimens.dialSize)
        let side = min(phiDial, size.width - FiveMinDimens.pageInset(horizontalSizeClass) * 2, size.height * 0.42)
        return max(160, side)
    }

    // MARK: - Compact (outer display / portrait phone)

    private func compactContent(dial: CGFloat, size: CGSize, cover: Bool) -> some View {
        /// φ panel ≈ width × 0.618 × φ, matching MP `--action-max` rhythm.
        let panelWidth = min(size.width * 0.618 * 1.618, 560)
        let topReserve: CGFloat = model.showInAppNudge ? topChromeNudge : FiveMinDimens.spaceLg
        let stackGap = cover ? FiveMinDimens.spaceSm : FiveMinDimens.spaceMd
        return VStack(spacing: 0) {
            if model.showInAppNudge {
                inAppNudgeBanner
                    .padding(.horizontal, pageInset)
                    .padding(.top, FiveMinDimens.spaceSm)
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    TimerStageView(dial: dial)
                    TimerActionsView(showScenes: $showScenes)
                        .padding(.top, stackGap)
                    dailyTipRow
                        .padding(.top, stackGap)
                    Spacer(minLength: cover ? FiveMinDimens.spaceMd : FiveMinDimens.spaceLg)
                }
                .frame(maxWidth: panelWidth)
                .frame(maxWidth: .infinity)
                .frame(minHeight: max(0, size.height - topReserve), alignment: .top)
                .padding(.horizontal, pageInset)
                .padding(.top, cover ? FiveMinDimens.spaceXs : FiveMinDimens.spaceSm)
                .padding(.bottom, cover ? FiveMinDimens.spaceLg : FiveMinDimens.spaceMd)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Wide (iPhone Duo inner / landscape / Split View)

    private func wideContent(dial: CGFloat, size: CGSize) -> some View {
        VStack(spacing: 0) {
            if model.showInAppNudge {
                inAppNudgeBanner
                    .padding(.horizontal, pageInset)
                    .padding(.bottom, FiveMinDimens.spaceSm)
            }

            HStack(alignment: .center, spacing: wideColumnGap) {
                TimerStageView(dial: dial)
                    .frame(maxWidth: .infinity)

                VStack(spacing: 0) {
                    TimerActionsView(showScenes: $showScenes)
                    dailyTipRow
                        .padding(.top, wideTipGap)
                }
                .frame(maxWidth: wideActionsMax(size.width))
            }
            .padding(.horizontal, pageInset)
            .padding(.vertical, wideVerticalPad)
            .frame(maxWidth: wideCanvasMax)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var wideColumnGap: CGFloat {
        #if os(visionOS)
        36
        #else
        FiveMinDimens.spaceMd
        #endif
    }

    private var wideTipGap: CGFloat {
        #if os(visionOS)
        32
        #else
        FiveMinDimens.spaceMd
        #endif
    }

    private var wideVerticalPad: CGFloat {
        #if os(visionOS)
        20
        #else
        FiveMinDimens.padY
        #endif
    }

    private var wideCanvasMax: CGFloat {
        #if os(visionOS)
        1120
        #else
        960
        #endif
    }

    private func wideActionsMax(_ width: CGFloat) -> CGFloat {
        #if os(visionOS)
        min(500, width * 0.44)
        #else
        min(420, width * 0.46)
        #endif
    }

    private var ambientAccessibilityValue: String {
        switch model.ambient {
        case "rain": return model.t("ambientRain")
        case "waves": return model.t("ambientWaves")
        case "clock": return model.t("ambientClock")
        default: return model.t("ambientOff")
        }
    }

    private var dailyTipRow: some View {
        let tip = RetentionFeatures.dailyTipForToday()
        return Button {
            dailyTipSlug = tip.slug
        } label: {
            HStack(alignment: .center, spacing: FiveMinDimens.spaceXs) {
                VStack(alignment: .leading, spacing: FiveMinDimens.spaceTiny) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(model.t("dailyTipLabel"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
                            .foregroundStyle(FiveMinColor.brandStrong)
                        Spacer(minLength: FiveMinDimens.spaceXs)
                        Text(model.t("dailyTipMore"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                            .foregroundStyle(FiveMinColor.muted)
                    }
                    Text(model.t(tip.titleKey))
                        .font(FiveMinFont.ui(FiveMinDimens.fsBody, weight: .semibold))
                        .foregroundStyle(FiveMinColor.ink)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(FiveMinColor.faint)
            }
            .padding(.horizontal, FiveMinDimens.padBody)
            .padding(.vertical, FiveMinDimens.spaceSm)
            .frame(minHeight: FiveMinDimens.tap)
            .background(FiveMinColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(model.t("dailyTipLabel")), \(model.t(tip.titleKey))")
    }

    /// 统计行分隔点：加粗、品牌色更醒目（· 字重几乎无效，用实心圆点）
}

// MARK: - Dial stage (owns remainMs / overtime tick invalidation)

private struct TimerStageView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let dial: CGFloat

    private var stageSpacing: CGFloat {
        #if os(visionOS)
        FiveMinDimens.spaceMd
        #else
        FiveMinDimens.stageGap
        #endif
    }

    private var ringColor: Color {
        switch model.phase {
        case .warn: return FiveMinColor.warn
        case .done: return FiveMinColor.danger
        default: return FiveMinColor.brand
        }
    }

    private var timeColor: Color {
        switch model.phase {
        case .warn: return FiveMinColor.warn
        case .done: return FiveMinColor.danger
        default: return FiveMinColor.ink
        }
    }

    private var statusColor: Color {
        switch model.phase {
        case .warn: return FiveMinColor.warn
        case .done: return FiveMinColor.danger
        default: return FiveMinColor.text
        }
    }

    var body: some View {
        let stroke = dial * FiveMinDimens.dialStrokeRatio
        let pulse = !reduceMotion && (model.phase == .warn || model.phase == .done)
        return VStack(spacing: stageSpacing) {
            ZStack {
                Circle()
                    .stroke(FiveMinColor.ring, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                Circle()
                    .trim(from: 0, to: model.inOvertime ? 1 : model.progress)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .linear(duration: 0.2), value: model.progress)
                DigitalWatchTime(
                    text: model.dialTimeText,
                    color: timeColor,
                    blinking: model.running && !reduceMotion
                )
                .frame(width: dial * 0.64)
            }
            .frame(width: dial, height: dial)
            .scaleEffect(pulse ? 1.018 : 1)
            .animation(
                pulse
                    ? .easeInOut(duration: model.phase == .done ? 0.625 : 0.9).repeatForever(autoreverses: true)
                    : (reduceMotion ? nil : .easeOut(duration: 0.2)),
                value: model.phase
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.t("stageLabel"))
            .accessibilityValue("\(model.statusText), \(model.dialTimeText)")
            .accessibilityAddTraits(model.phase == .done ? .isButton : [])
            .accessibilityHint(model.phase == .done ? model.t("again") : "")
            .accessibilityAction {
                if model.phase == .done { model.realert() }
            }
            .onTapGesture {
                if model.phase == .done { model.realert() }
            }

            VStack(spacing: FiveMinDimens.spaceXs) {
                Text(model.statusText)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: model.phase == .done ? .semibold : .medium))
                    .foregroundStyle(statusColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, FiveMinDimens.spaceSm)

                statsRow

                if model.canRecoverStreak {
                    Text(model.t("streakRecoverHint"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                        .foregroundStyle(FiveMinColor.brandStrong)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, FiveMinDimens.padBody)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var statsRow: some View {
        Group {
            if model.statsCount <= 0 {
                Text("\(model.t("dailyStatsLabel")) · \(model.t("dailyStatsEmpty"))")
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                    .foregroundStyle(FiveMinColor.muted)
            } else {
                HStack(spacing: FiveMinDimens.spaceXs) {
                    Text(model.t("dailyStatsLabel"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                    Circle()
                        .fill(FiveMinColor.brandStrong)
                        .frame(width: 4, height: 4)
                    Text("\(model.statsCount)\(model.t("dailyStatsCountUnit"))")
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
                        .foregroundStyle(FiveMinColor.ink)
                    Circle()
                        .fill(FiveMinColor.brandStrong)
                        .frame(width: 4, height: 4)
                    Text("\(model.statsMinutes())\(model.t("dailyStatsMinutesUnit"))")
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .semibold))
                        .foregroundStyle(FiveMinColor.ink)
                }
            }
        }
        .multilineTextAlignment(.center)
    }
}

// MARK: - Actions (isolated from dial ticks)

private struct TimerActionsView: View {
    @Environment(TimerViewModel.self) private var model
    @Binding var showScenes: Bool

    private var setupEnabled: Bool { model.canEditSetup }
    private var scenePlaceholder: Bool { model.activeSceneId == nil }
    private var sceneLabel: String {
        model.sceneLabel(for: model.activeSceneId) ?? model.t("scenePlaceholder")
    }

    var body: some View {
        VStack(spacing: actionsSectionGap) {
            VStack(spacing: FiveMinDimens.controlGap) {
                HStack(spacing: FiveMinDimens.controlGap) {
                    Button {
                        model.toggleStart()
                    } label: {
                        Text(model.startLabel)
                            .frame(maxWidth: .infinity)
                    }
                    .fiveMinProminentButton()
                    Button {
                        model.reset()
                    } label: {
                        Text(model.t("reset"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SecondaryButtonStyle(enabled: model.canReset))
                    .disabled(!model.canReset)
                }

                if model.canIgnoreFinish {
                    Button {
                        model.ignoreLastSession()
                    } label: {
                        Text(model.t("finishIgnore"))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(FiveMinColor.danger)
                }
            }

            VStack(spacing: actionsChipGap) {
                sceneMenuButton
                if !model.chipSceneIds.isEmpty {
                    suggestedChips
                }
            }
        }
    }

    private var actionsSectionGap: CGFloat {
        #if os(visionOS)
        36
        #else
        FiveMinDimens.sectionGap
        #endif
    }

    private var actionsChipGap: CGFloat {
        #if os(visionOS)
        20
        #else
        FiveMinDimens.spaceXs
        #endif
    }

    private var sceneMenuButton: some View {
        Button {
            showScenes = true
        } label: {
            HStack(spacing: FiveMinDimens.spaceXs) {
                Text(sceneLabel)
                    .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .medium))
                    .foregroundStyle(scenePlaceholder ? FiveMinColor.muted : FiveMinColor.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(FiveMinColor.faint)
                    .symbolRenderingMode(.hierarchical)
            }
            .padding(.horizontal, FiveMinDimens.padBody)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.tap)
            .background(FiveMinColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!setupEnabled)
        .opacity(setupEnabled ? 1 : 0.72)
        .accessibilityLabel(model.t("scenesLabel"))
        .accessibilityValue(sceneLabel)
    }

    private var suggestedChips: some View {
        Group {
            #if os(visionOS)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 78), spacing: FiveMinDimens.spaceSm)],
                alignment: .center,
                spacing: FiveMinDimens.spaceMd
            ) {
                chipButtons
            }
            #else
            ChipFlowLayout(spacing: chipFlowSpacing) {
                chipButtons
            }
            #endif
        }
        .frame(maxWidth: .infinity)
        .padding(.top, chipTopPad)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t(SceneRanker.labelKey))
    }

    private var chipTopPad: CGFloat {
        #if os(visionOS)
        FiveMinDimens.spaceXs
        #else
        0
        #endif
    }

    private var chipFlowSpacing: CGFloat {
        #if os(visionOS)
        FiveMinDimens.spaceSm
        #else
        FiveMinDimens.spaceXs
        #endif
    }

    @ViewBuilder
    private var chipButtons: some View {
        ForEach(model.chipSceneIds, id: \.self) { id in
            let active = id == model.activeSceneId
            Button {
                guard setupEnabled else { return }
                model.selectScene(id)
            } label: {
                Text(model.sceneTitle(for: id) ?? id)
                    .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? FiveMinColor.brandStrong : FiveMinColor.ink)
                    .lineLimit(1)
                    .padding(.horizontal, FiveMinDimens.spaceSm)
                    .frame(minHeight: FiveMinDimens.chipH)
                    .background(active ? FiveMinColor.brandSoft : FiveMinColor.surface)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize(horizontal: true, vertical: false)
            .frame(minHeight: FiveMinDimens.tap)
            .disabled(!setupEnabled)
            .opacity(setupEnabled ? 1 : 0.72)
            .accessibilityLabel(model.sceneTitle(for: id) ?? id)
            .accessibilityAddTraits(active ? .isSelected : [])
        }
    }
}

// MARK: - Ritual sheet

private struct RitualSheetView: View {
    @Environment(TimerViewModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let pack = model.ritualPackForActiveScene()
        let steps = pack.stepKeys
        return NavigationStack {
            List {
                Section {
                    Toggle(isOn: $model.ritualUp) {
                        Text(model.t(steps.count > 0 ? steps[0] : "standRitualStepUp"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.ink)
                    }
                    .tint(FiveMinColor.brand)
                    .fiveMinListRow()
                    Toggle(isOn: $model.ritualStretch) {
                        Text(model.t(steps.count > 1 ? steps[1] : "standRitualStepStretch"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.ink)
                    }
                    .tint(FiveMinColor.brand)
                    .fiveMinListRow()
                    Toggle(isOn: $model.ritualLeave) {
                        Text(model.t(steps.count > 2 ? steps[2] : "standRitualStepLeave"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.ink)
                    }
                    .tint(FiveMinColor.brand)
                    .fiveMinListRow()
                }
            }
            .fiveMinGroupedList()
            .navigationTitle(model.t(pack.titleKey))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.t("standRitualSkip")) {
                        model.dismissRitual()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(model.t("standRitualDone")) {
                        model.dismissRitual()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(FiveMinColor.brandStrong)
                }
            }
        }
    }
}

// MARK: - Scene picker

/// Suggested + catalog reuse the same scene.id; LazyVStack needs a group-scoped identity.
private struct ScenePickerRow: Identifiable {
    let id: String
    let scene: SceneDTO

    init(groupId: String, scene: SceneDTO) {
        self.id = "\(groupId):\(scene.id)"
        self.scene = scene
    }
}

struct ScenePickerView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(model.pickerGroups) { group in
                    let items = model.scenes(inGroup: group.id)
                    if !items.isEmpty {
                        Section {
                            ForEach(items.map { ScenePickerRow(groupId: group.id, scene: $0) }) { row in
                                let scene = row.scene
                                let active = scene.id == model.activeSceneId
                                Button {
                                    model.selectScene(scene.id)
                                    dismiss()
                                } label: {
                                    HStack {
                                        Text(model.sceneLabel(for: scene.id) ?? scene.id)
                                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                                            .foregroundStyle(FiveMinColor.ink)
                                        Spacer(minLength: 0)
                                        if active {
                                            Image(systemName: "checkmark")
                                                .font(FiveMinFont.ui(15, weight: .semibold))
                                                .foregroundStyle(FiveMinColor.brandStrong)
                                        }
                                    }
                                    .fiveMinListRow()
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            Text(model.t(group.labelKey))
                        }
                    }
                }
            }
            .fiveMinGroupedList()
            .task { model.refreshSuggested() }
            .navigationTitle(model.t("scenesLabel"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(model.t("closeLabel")) { dismiss() }
                }
            }
        }
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.controlH)
            .foregroundStyle(.white)
            .background(FiveMinColor.brand)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.controlH)
            .foregroundStyle(enabled ? FiveMinColor.ink : FiveMinColor.muted)
            .background(resetFill(enabled: enabled))
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
    }

    private func resetFill(enabled: Bool) -> Color {
        #if os(visionOS)
        Color.primary.opacity(enabled ? 0.16 : 0.08)
        #else
        enabled ? FiveMinColor.ghostBg : FiveMinColor.ghostBg.opacity(0.72)
        #endif
    }
}

/// Tertiary undo — quieter than primary/secondary, solid danger border (aligned with Android/MP).
struct IgnoreButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FiveMinFont.ui(15, weight: .medium))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.controlH)
            .foregroundStyle(FiveMinColor.danger)
            .background(FiveMinColor.dangerSoft)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

/// Compact brand CTA for list rows / steppers (below primary 52pt height).
struct CompactBrandButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FiveMinFont.ui(13, weight: .semibold))
            .foregroundStyle(FiveMinColor.brandStrong)
            .padding(.horizontal, FiveMinDimens.spaceSm)
            .frame(minHeight: FiveMinDimens.tap)
            .background(
                configuration.isPressed
                    ? FiveMinColor.brandSoft
                    : FiveMinColor.brandSoft.opacity(0.85)
            )
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusSm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radiusSm, style: .continuous)
                    .strokeBorder(FiveMinColor.brand.opacity(0.28), lineWidth: PlatformDisplay.hairline(scale: 2))
            )
            .opacity(configuration.isPressed ? 0.9 : 1)
    }
}

/// Quick-minute chips in scene editor.
struct ChipToggleButtonStyle: ButtonStyle {
    var selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.chipH)
            .foregroundStyle(selected ? FiveMinColor.brandStrong : FiveMinColor.text)
            .background(selected ? FiveMinColor.brandSoft : FiveMinColor.ghostBg.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusSm, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radiusSm, style: .continuous)
                    .strokeBorder(
                        selected ? FiveMinColor.brand.opacity(0.28) : FiveMinColor.line.opacity(0.9),
                        lineWidth: 1
                    )
            )
            .opacity(configuration.isPressed ? 0.9 : 1)
    }
}

/// Wraps suggested scene chips when a single row would clip on Duo cover / Split View.
private struct ChipFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth: CGFloat
        if let width = proposal.width, width.isFinite, width > 0 {
            maxWidth = width
        } else {
            maxWidth = .infinity
        }
        return arrange(in: maxWidth, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let placed = arrange(in: bounds.width, subviews: subviews)
        for (index, origin) in placed.origins.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: ProposedViewSize(placed.sizes[index])
            )
        }
    }

    private func arrange(in maxWidth: CGFloat, subviews: Subviews) -> (size: CGSize, origins: [CGPoint], sizes: [CGSize]) {
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        var width: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            sizes.append(size)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowH + spacing
                rowH = 0
            }
            origins.append(CGPoint(x: x, y: y))
            rowH = max(rowH, size.height)
            x += size.width + spacing
            width = max(width, min(maxWidth, x - spacing))
        }
        if maxWidth.isFinite, maxWidth > 0 {
            var rowStart = 0
            while rowStart < origins.count {
                var rowEnd = rowStart + 1
                while rowEnd < origins.count, origins[rowEnd].y == origins[rowStart].y {
                    rowEnd += 1
                }
                let last = rowEnd - 1
                let rowWidth = origins[last].x + sizes[last].width
                let inset = max(0, (maxWidth - rowWidth) / 2)
                if inset > 0 {
                    for i in rowStart..<rowEnd {
                        origins[i].x += inset
                    }
                }
                rowStart = rowEnd
            }
        }
        let height = subviews.isEmpty ? 0 : y + rowH
        return (CGSize(width: maxWidth.isFinite ? maxWidth : width, height: height), origins, sizes)
    }
}
