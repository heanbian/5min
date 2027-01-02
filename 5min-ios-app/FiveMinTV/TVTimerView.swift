import SwiftUI

/// 10-foot tokens. Fibonacci steps 13 · 21 · 34 · 55 · 89 keep the TV grid aligned with the other apps.
private enum TVDimens {
    static let padX: CGFloat = 89
    static let padY: CGFloat = 55
    static let gapMd: CGFloat = 34
    static let gapSm: CGFloat = 21
    static let gapXs: CGFloat = 13
    static let logo: CGFloat = 55
    static let cardMax: CGFloat = 890
    static let chipH: CGFloat = 55
    static let title: CGFloat = 34
    static let body: CGFloat = 21
    static let caption: CGFloat = 17
}

/// Remote-first timer for Apple TV. Shares `TimerViewModel` with the other Apple apps.
struct TVRootView: View {
    @Environment(TimerViewModel.self) private var model

    var body: some View {
        let isRTL = PlatformDisplay.isRTL(locale: model.locale)
        Group {
            if model.privacyAccepted {
                TVTimerView()
            } else {
                TVPrivacyView()
            }
        }
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
    }
}

private struct TVPrivacyView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var agreed = false
    @FocusState private var focus: PrivacyFocus?

    private enum PrivacyFocus: Hashable {
        case check, privacy, terms, agree
    }

    var body: some View {
        ZStack {
            FiveMinColor.bg
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: TVDimens.gapMd) {
                HStack(spacing: TVDimens.gapXs) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: TVDimens.logo, height: TVDimens.logo)
                        .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusLogo, style: .continuous))
                        .accessibilityHidden(true)
                    Text(model.t("brandTitle"))
                        .font(.title.weight(.semibold))
                        .foregroundStyle(FiveMinColor.ink)
                        .lineLimit(1)
                }

                Text(model.t("privacyTitle"))
                    .font(.headline)
                    .foregroundStyle(FiveMinColor.ink)

                Text(model.t("privacyMessage"))
                    .font(.body)
                    .foregroundStyle(FiveMinColor.text)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    agreed.toggle()
                } label: {
                    Label {
                        Text(model.t("privacyCheckLabel"))
                            .font(.body)
                    } icon: {
                        Image(systemName: agreed ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                    }
                    .foregroundStyle(agreed ? FiveMinColor.brandStrong : FiveMinColor.ink)
                    .frame(maxWidth: .infinity, minHeight: TVDimens.chipH, alignment: .leading)
                }
                .focused($focus, equals: .check)
                .accessibilityAddTraits(agreed ? [.isButton, .isSelected] : .isButton)

                HStack(spacing: TVDimens.gapSm) {
                    Button(model.t("privacyLink")) {
                        openTrusted("https://5min.chat/privacy.html")
                    }
                    .buttonStyle(.bordered)
                    .focused($focus, equals: .privacy)

                    Button(model.t("termsLink")) {
                        openTrusted("https://5min.chat/terms.html")
                    }
                    .buttonStyle(.bordered)
                    .focused($focus, equals: .terms)
                }

                Button(model.t("privacyAgree")) {
                    guard agreed else { return }
                    model.acceptPrivacy()
                }
                .buttonStyle(.borderedProminent)
                .tint(FiveMinColor.brand)
                .disabled(!agreed)
                .focused($focus, equals: .agree)

                Text(model.t("privacyFooter"))
                    .font(.caption)
                    .foregroundStyle(FiveMinColor.muted)
            }
            .padding(TVDimens.padY)
            .frame(maxWidth: TVDimens.cardMax, alignment: .leading)
            .background(FiveMinColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusDialog, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FiveMinDimens.radiusDialog, style: .continuous)
                    .stroke(FiveMinColor.line, lineWidth: 1)
            )
        }
        .onAppear { focus = .check }
    }

    private func openTrusted(_ string: String) {
        guard let url = TrustedURL.parse(string) else { return }
        openURL(url)
    }
}

private struct TVTimerView: View {
    @Environment(TimerViewModel.self) private var model
    @FocusState private var focus: TimerFocus?

    private enum TimerFocus: Hashable {
        case start, reset, preset(Int), scene(String)
    }

    var body: some View {
        GeometryReader { geo in
            let watchW = min(geo.size.width * 0.38, 620)
            let watchH = watchW / 3
            ZStack {
                FiveMinColor.bg
                .ignoresSafeArea()

                HStack(alignment: .center, spacing: TVDimens.padX) {
                    dial(watchW: watchW, watchH: watchH)
                    controls
                }
                .padding(.horizontal, TVDimens.padX)
                .padding(.vertical, TVDimens.padY)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { focus = .start }
    }

    private func dial(watchW: CGFloat, watchH: CGFloat) -> some View {
        VStack(spacing: TVDimens.gapMd) {
            HStack(spacing: TVDimens.gapXs) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: TVDimens.logo, height: TVDimens.logo)
                    .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusLogo, style: .continuous))
                    .accessibilityHidden(true)
                Text(model.brandTitle)
                    .font(.title.weight(.semibold))
                    .foregroundStyle(FiveMinColor.ink)
                    .lineLimit(1)
            }

            DigitalWatchTime(
                text: model.dialTimeText,
                color: tvTimeColor,
                blinking: model.running
            )
            .frame(width: watchW, height: watchH)
            .accessibilityLabel(model.dialTimeText)

            Text(model.statusText)
                .font(.title2.weight(.medium))
                .foregroundStyle(tvStatusColor)
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        let presetMin = Int(model.totalMs / 60_000)
        let sceneColumns = [
            GridItem(.flexible(), spacing: TVDimens.gapSm),
            GridItem(.flexible(), spacing: TVDimens.gapSm),
            GridItem(.flexible(), spacing: TVDimens.gapSm),
        ]
        return VStack(alignment: .leading, spacing: TVDimens.padY) {
            Text(model.t("presetsLabel"))
                .font(.headline.weight(.medium))
                .foregroundStyle(FiveMinColor.muted)

            HStack(spacing: TVDimens.gapMd) {
                ForEach(model.catalog.presetsMin, id: \.self) { minutes in
                    let active = minutes == presetMin
                    Button("\(minutes)") {
                        model.setPreset(minutes: minutes, sceneId: model.activeSceneId)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(active ? FiveMinColor.brand : FiveMinColor.ink)
                    .disabled(!model.canEditSetup)
                    .focused($focus, equals: .preset(minutes))
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }

            HStack(spacing: TVDimens.gapMd) {
                Button(model.startLabel) {
                    model.toggleStart()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(FiveMinColor.brand)
                .focused($focus, equals: .start)

                Button(model.t("reset")) {
                    model.reset()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(FiveMinColor.muted)
                .disabled(!model.canReset)
                .opacity(model.canReset ? 1 : 0.7)
                .focused($focus, equals: .reset)
            }

            LazyVGrid(columns: sceneColumns, alignment: .leading, spacing: TVDimens.gapSm) {
                ForEach(Array(model.chipSceneIds.prefix(6)), id: \.self) { id in
                    let active = id == model.activeSceneId
                    Button {
                        model.selectScene(id)
                    } label: {
                        Text(model.sceneTitle(for: id) ?? id)
                            .frame(maxWidth: .infinity, minHeight: TVDimens.chipH)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(active ? FiveMinColor.brand : FiveMinColor.ink)
                    .disabled(!model.canEditSetup)
                    .focused($focus, equals: .scene(id))
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: 34 * 21, alignment: .leading)
        .padding(.leading, TVDimens.gapSm)
    }

    private var tvTimeColor: Color {
        switch model.phase {
        case .warn: return FiveMinColor.warn
        case .done: return FiveMinColor.danger
        default: return FiveMinColor.ink
        }
    }

    private var tvStatusColor: Color {
        switch model.phase {
        case .warn: return FiveMinColor.warn
        case .done: return FiveMinColor.danger
        default: return FiveMinColor.muted
        }
    }
}
