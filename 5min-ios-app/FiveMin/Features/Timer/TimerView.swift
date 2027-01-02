import SwiftUI
import UIKit

private struct TipSlug: Identifiable, Hashable {
    let id: String
    init(_ id: String) { self.id = id }
}

struct TimerView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.displayScale) private var displayScale
    @ScaledMetric(relativeTo: .body) private var topChromeIdle: CGFloat = 72
    @ScaledMetric(relativeTo: .body) private var topChromeNudge: CGFloat = 148
    @State private var showScenes = false
    @State private var dailyTipSlug: String?

    private var hairline: CGFloat { PlatformDisplay.hairline(scale: displayScale) }

    var body: some View {
        let isRTL = PlatformDisplay.isRTL(locale: model.locale)
        GeometryReader { geo in
            let wide = shouldUseWideLayout(size: geo.size)
            let outer = shouldUseOuterCompact(size: geo.size)
            let dial = dialSize(for: geo.size, wide: wide)

            ZStack {
                // Phase-only background — isolated from dial tick invalidation.
                TimerPhaseBackground(size: geo.size)

                Group {
                    if wide {
                        wideContent(dial: dial, size: geo.size)
                    } else if outer {
                        outerCompactContent(size: geo.size)
                    } else {
                        compactContent(dial: dial, size: geo.size)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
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
        .overlay(
            RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous)
                .strokeBorder(FiveMinColor.brand.opacity(0.18), lineWidth: hairline)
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

    /// iPhone Duo outer (~678pt) / very short compact window: one-tap start without the full home stack.
    /// Keep the cap below a standard iPhone tab content height so the home dial still shows.
    private func shouldUseOuterCompact(size: CGSize) -> Bool {
        !shouldUseWideLayout(size: size) && size.width <= 560 && size.height <= 700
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
            Button(model.startLabel) { model.toggleStart() }
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: min(280, size.width - FiveMinDimens.padX * 2))
            if model.canReset {
                Button(model.t("reset")) { model.reset() }
                    .buttonStyle(SecondaryButtonStyle(enabled: true))
                    .frame(maxWidth: min(280, size.width - FiveMinDimens.padX * 2))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, FiveMinDimens.padX)
    }

    private func dialSize(for size: CGSize, wide: Bool) -> CGFloat {
        if wide {
            let side = min(size.height * 0.62, size.width * 0.42, 320)
            return max(180, side)
        }
        let phiDial = min(size.width * 0.618, FiveMinDimens.dialSize)
        let side = min(phiDial, size.width - FiveMinDimens.padX * 2, size.height * 0.42)
        return max(160, side)
    }

    // MARK: - Compact (outer display / portrait phone)

    private func compactContent(dial: CGFloat, size: CGSize) -> some View {
        /// φ panel ≈ width × 0.618 × φ, matching MP `--action-max` rhythm.
        let panelWidth = min(size.width * 0.618 * 1.618, 560)
        let topReserve: CGFloat = model.showInAppNudge ? topChromeNudge : topChromeIdle
        return VStack(spacing: 0) {
            topBar
                .padding(.horizontal, FiveMinDimens.padX)
                .padding(.top, FiveMinDimens.padY)

            if model.showInAppNudge {
                inAppNudgeBanner
                    .padding(.horizontal, FiveMinDimens.padX)
                    .padding(.top, FiveMinDimens.spaceSm)
            }

            // 数学之美: top-weighted φ stack — major siblings share spaceMd (21);
            // leftover height settles below chips (not as a void under the dial).
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    TimerStageView(dial: dial)
                    TimerActionsView(showScenes: $showScenes)
                        .padding(.top, FiveMinDimens.spaceMd)
                    dailyTipRow
                        .padding(.top, FiveMinDimens.spaceMd)
                    Spacer(minLength: FiveMinDimens.spaceLg)
                }
                .frame(maxWidth: panelWidth)
                .frame(maxWidth: .infinity)
                .frame(minHeight: max(0, size.height - topReserve), alignment: .top)
                .padding(.horizontal, FiveMinDimens.padX)
                .padding(.top, FiveMinDimens.spaceSm)
                .padding(.bottom, FiveMinDimens.spaceMd)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Wide (iPhone Duo inner / landscape / Split View)

    private func wideContent(dial: CGFloat, size: CGSize) -> some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, FiveMinDimens.padX)
                .padding(.top, FiveMinDimens.padY)
                .padding(.bottom, FiveMinDimens.spaceSm)

            if model.showInAppNudge {
                inAppNudgeBanner
                    .padding(.horizontal, FiveMinDimens.padX)
                    .padding(.bottom, FiveMinDimens.spaceSm)
            }

            HStack(alignment: .center, spacing: FiveMinDimens.spaceMd) {
                TimerStageView(dial: dial)
                    .frame(maxWidth: .infinity)

                VStack(spacing: 0) {
                    TimerActionsView(showScenes: $showScenes)
                    dailyTipRow
                        .padding(.top, FiveMinDimens.spaceMd)
                }
                .frame(maxWidth: min(420, size.width * 0.46))
            }
            .padding(.horizontal, FiveMinDimens.padX)
            .padding(.bottom, FiveMinDimens.padY)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: FiveMinDimens.spaceSm) {
            HStack(spacing: FiveMinDimens.spaceXs) {
                Image("Logo")
                    .resizable()
                    .renderingMode(.original)
                    .scaledToFit()
                    .frame(width: FiveMinDimens.logoSize, height: FiveMinDimens.logoSize)
                    .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusLogo, style: .continuous))
                    .accessibilityHidden(true)
                Text(model.brandTitle)
                    .font(FiveMinFont.ui(FiveMinDimens.fsTitle, weight: .semibold))
                    .foregroundStyle(FiveMinColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: FiveMinDimens.topbarH)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(model.t("brandTitle"))

            Button {
                model.cycleAmbient()
            } label: {
                Image(systemName: model.ambient == "off" ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(FiveMinFont.ui(FiveMinDimens.fsTitle, weight: .semibold))
                    .foregroundStyle(model.ambient == "off" ? FiveMinColor.muted.opacity(0.62) : FiveMinColor.text)
                    .frame(width: FiveMinDimens.topbarH, height: FiveMinDimens.topbarH)
                    .background(FiveMinColor.ghostBg.opacity(0.72))
                    .clipShape(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.t("ambientLabel"))
            .accessibilityValue(ambientAccessibilityValue)
        }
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
                    .foregroundStyle(FiveMinColor.muted)
            }
            .padding(.horizontal, FiveMinDimens.padBody)
            .padding(.vertical, FiveMinDimens.spaceSm)
            .frame(minHeight: FiveMinDimens.tap)
            .background(FiveMinColor.surface.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radiusCard, style: .continuous)
                    .strokeBorder(FiveMinColor.line.opacity(0.85), lineWidth: hairline)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(model.t("dailyTipLabel")), \(model.t(tip.titleKey))")
    }

    /// 统计行分隔点：加粗、品牌色更醒目（· 字重几乎无效，用实心圆点）
}

// MARK: - Phase background (isolated from dial ticks)

private struct TimerPhaseBackground: View {
    @Environment(TimerViewModel.self) private var model
    let size: CGSize

    private var bgColors: [Color] {
        switch model.phase {
        case .warn: return [FiveMinColor.warnSoft, FiveMinColor.warnBottom]
        case .done: return [FiveMinColor.dangerSoft, FiveMinColor.dangerBottom]
        default: return [FiveMinColor.bg, FiveMinColor.bg2, FiveMinColor.bgBottom]
        }
    }

    private var glowColor: Color {
        switch model.phase {
        case .warn: return FiveMinColor.warnGlow
        case .done: return FiveMinColor.dangerGlow
        default: return FiveMinColor.glow
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: bgColors, startPoint: .top, endPoint: .bottom)
            RadialGradient(
                colors: [glowColor.opacity(0.95), .clear],
                center: UnitPoint(x: 0.5, y: -0.02),
                startRadius: 0,
                endRadius: min(size.width, size.height) * 0.95
            )
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Dial stage (owns remainMs / overtime tick invalidation)

private struct TimerStageView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let dial: CGFloat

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
        let dialGlow: Color = {
            switch model.phase {
            case .warn: return FiveMinColor.warnSoft
            case .done: return FiveMinColor.dangerSoft
            default: return FiveMinColor.brandSoft
            }
        }()
        let pulse = !reduceMotion && (model.phase == .warn || model.phase == .done)
        return VStack(spacing: FiveMinDimens.stageGap) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [dialGlow.opacity(0.95), dialGlow.opacity(0)],
                            center: UnitPoint(x: 0.5, y: 0.42),
                            startRadius: 0,
                            endRadius: dial * 0.42
                        )
                    )
                    .frame(width: dial * 0.84, height: dial * 0.84)
                    .allowsHitTesting(false)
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
                    .foregroundStyle(FiveMinColor.text)
            } else {
                HStack(spacing: FiveMinDimens.spaceXs) {
                    Text(model.t("dailyStatsLabel"))
                        .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                        .foregroundStyle(FiveMinColor.text)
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
    @Environment(\.displayScale) private var displayScale
    @Binding var showScenes: Bool

    private var hairline: CGFloat { PlatformDisplay.hairline(scale: displayScale) }
    private var setupEnabled: Bool { model.canEditSetup }
    private var scenePlaceholder: Bool { model.activeSceneId == nil }
    private var sceneLabel: String {
        model.sceneLabel(for: model.activeSceneId) ?? model.t("scenePlaceholder")
    }

    var body: some View {
        VStack(spacing: FiveMinDimens.sectionGap) {
            VStack(spacing: FiveMinDimens.controlGap) {
                HStack(spacing: FiveMinDimens.controlGap) {
                    Button(model.startLabel) { model.toggleStart() }
                        .buttonStyle(PrimaryButtonStyle())
                    Button(model.t("reset")) { model.reset() }
                        .buttonStyle(SecondaryButtonStyle(enabled: model.canReset))
                        .disabled(!model.canReset)
                }

                if model.canIgnoreFinish {
                    Button(model.t("finishIgnore")) { model.ignoreLastSession() }
                        .buttonStyle(IgnoreButtonStyle())
                        .frame(maxWidth: .infinity)
                }
            }

            VStack(spacing: FiveMinDimens.spaceXs) {
                sceneMenuButton
                if !model.chipSceneIds.isEmpty {
                    suggestedChips
                }
            }
        }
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
                    .foregroundStyle(FiveMinColor.muted)
                    .symbolRenderingMode(.hierarchical)
            }
            .padding(.horizontal, FiveMinDimens.padBody)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.tap)
            .background(FiveMinColor.ghostBg.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous)
                    .strokeBorder(FiveMinColor.line, lineWidth: hairline)
            )
        }
        .buttonStyle(.plain)
        .disabled(!setupEnabled)
        .opacity(setupEnabled ? 1 : 0.55)
        .accessibilityLabel(model.t("scenesLabel"))
        .accessibilityValue(sceneLabel)
    }

    private var suggestedChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: FiveMinDimens.spaceXs) {
                ForEach(model.chipSceneIds, id: \.self) { id in
                    let active = id == model.activeSceneId
                    Button {
                        guard setupEnabled else { return }
                        model.selectScene(id)
                    } label: {
                        Text(model.sceneTitle(for: id) ?? id)
                            .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: active ? .semibold : .medium))
                            .foregroundStyle(active ? FiveMinColor.brandStrong : FiveMinColor.text)
                            .lineLimit(1)
                            .padding(.horizontal, FiveMinDimens.padBody)
                            .frame(height: FiveMinDimens.suggestedChipH)
                            .background(active ? FiveMinColor.brandSoft : FiveMinColor.surface.opacity(0.92))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        active ? FiveMinColor.brand.opacity(0.32) : FiveMinColor.line,
                                        lineWidth: hairline
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!setupEnabled)
                    .opacity(setupEnabled ? 1 : 0.55)
                    .accessibilityLabel(model.sceneTitle(for: id) ?? id)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.vertical, FiveMinDimens.spaceTiny)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t(SceneRanker.labelKey))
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
                    .frame(minHeight: FiveMinDimens.rowH)
                    Toggle(isOn: $model.ritualStretch) {
                        Text(model.t(steps.count > 1 ? steps[1] : "standRitualStepStretch"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.ink)
                    }
                    .tint(FiveMinColor.brand)
                    .frame(minHeight: FiveMinDimens.rowH)
                    Toggle(isOn: $model.ritualLeave) {
                        Text(model.t(steps.count > 2 ? steps[2] : "standRitualStepLeave"))
                            .font(FiveMinFont.ui(FiveMinDimens.fsUi))
                            .foregroundStyle(FiveMinColor.ink)
                    }
                    .tint(FiveMinColor.brand)
                    .frame(minHeight: FiveMinDimens.rowH)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FiveMinColor.bg2)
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
                                            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.tap, alignment: .leading)
                                        if active {
                                            Image(systemName: "checkmark")
                                                .font(FiveMinFont.ui(15, weight: .semibold))
                                                .foregroundStyle(FiveMinColor.brandStrong)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(active ? FiveMinColor.brandSoft.opacity(0.65) : FiveMinColor.surface)
                            }
                        } header: {
                            Text(model.t(group.labelKey))
                                .font(FiveMinFont.ui(13, weight: .semibold))
                                .foregroundStyle(FiveMinColor.muted)
                                .textCase(nil)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FiveMinColor.bg2)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FiveMinFont.ui(17, weight: .semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.controlH)
            .foregroundStyle(.white)
            .background(FiveMinColor.brand)
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous))
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var enabled: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FiveMinFont.ui(17, weight: .semibold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.controlH)
            .foregroundStyle(enabled ? FiveMinColor.ink : FiveMinColor.muted.opacity(0.55))
            .background(
                configuration.isPressed
                    ? FiveMinColor.ghostBg
                    : FiveMinColor.surface.opacity(0.92)
            )
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous)
                    .strokeBorder(
                        enabled ? FiveMinColor.line : FiveMinColor.line.opacity(0.5),
                        lineWidth: PlatformDisplay.hairline(scale: displayScale)
                    )
            )
            .opacity(configuration.isPressed ? 0.92 : 1)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Tertiary undo — quieter than primary/secondary, solid danger border (aligned with Android/MP).
struct IgnoreButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FiveMinFont.ui(15, weight: .medium))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: FiveMinDimens.controlH)
            .foregroundStyle(FiveMinColor.danger)
            .background(
                configuration.isPressed
                    ? FiveMinColor.dangerSoft
                    : FiveMinColor.surface.opacity(0.88)
            )
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radius, style: .continuous)
                    .strokeBorder(
                        FiveMinColor.danger.opacity(configuration.isPressed ? 0.5 : 0.32),
                        lineWidth: 1
                    )
            )
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.98 : 1)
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
