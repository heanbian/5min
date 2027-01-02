import SwiftUI

/// 10-foot tokens. Fibonacci steps 13 · 21 · 34 · 55 · 89 keep the TV grid aligned with the other apps.
private enum TVDimens {
    static let padX: CGFloat = 89
    static let padY: CGFloat = 55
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
            LinearGradient(
                colors: [FiveMinColor.bg, FiveMinColor.bg2, FiveMinColor.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: TVDimens.gapSm) {
                HStack(spacing: TVDimens.gapXs) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: TVDimens.logo, height: TVDimens.logo)
                        .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusLogo, style: .continuous))
                        .accessibilityHidden(true)
                    Text(model.t("brandTitle"))
                        .font(FiveMinFont.ui(TVDimens.title, weight: .semibold))
                        .foregroundStyle(FiveMinColor.ink)
                        .lineLimit(1)
                }

                Text(model.t("privacyTitle"))
                    .font(FiveMinFont.ui(TVDimens.body, weight: .semibold))
                    .foregroundStyle(FiveMinColor.ink)

                Text(model.t("privacyMessage"))
                    .font(FiveMinFont.ui(TVDimens.body))
                    .foregroundStyle(FiveMinColor.text)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    agreed.toggle()
                } label: {
                    Label {
                        Text(model.t("privacyCheckLabel"))
                            .font(FiveMinFont.ui(TVDimens.body))
                    } icon: {
                        Image(systemName: agreed ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: TVDimens.body))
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
                    .focused($focus, equals: .privacy)

                    Button(model.t("termsLink")) {
                        openTrusted("https://5min.chat/terms.html")
                    }
                    .focused($focus, equals: .terms)
                }

                Button(model.t("privacyAgree")) {
                    guard agreed else { return }
                    model.acceptPrivacy()
                }
                .disabled(!agreed)
                .focused($focus, equals: .agree)

                Text(model.t("privacyFooter"))
                    .font(FiveMinFont.ui(TVDimens.caption))
                    .foregroundStyle(FiveMinColor.text)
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
            let watchW = min(geo.size.width * 0.42, 618)
            let watchH = watchW / 3
            ZStack {
                LinearGradient(
                    colors: [FiveMinColor.bg, FiveMinColor.glow, FiveMinColor.bgBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                HStack(alignment: .center, spacing: TVDimens.padY) {
                    dial(watchW: watchW, watchH: watchH)
                    controls
                }
                .padding(.horizontal, TVDimens.padX)
                .padding(.vertical, TVDimens.padY)
            }
        }
        .onAppear { focus = .start }
    }

    private func dial(watchW: CGFloat, watchH: CGFloat) -> some View {
        VStack(spacing: TVDimens.gapSm) {
            HStack(spacing: TVDimens.gapXs) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: TVDimens.logo, height: TVDimens.logo)
                    .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusLogo, style: .continuous))
                    .accessibilityHidden(true)
                Text(model.brandTitle)
                    .font(FiveMinFont.ui(TVDimens.title, weight: .semibold))
                    .foregroundStyle(FiveMinColor.ink)
                    .lineLimit(1)
            }

            DigitalWatchTime(
                text: model.dialTimeText,
                color: model.phase == .warn || model.inOvertime ? FiveMinColor.warn : FiveMinColor.brandStrong,
                blinking: model.running
            )
            .frame(width: watchW, height: watchH)
            .accessibilityLabel(model.dialTimeText)

            Text(model.statusText)
                .font(FiveMinFont.ui(TVDimens.body, weight: .medium))
                .foregroundStyle(model.phase == .warn || model.inOvertime ? FiveMinColor.warn : FiveMinColor.text)
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        let presetMin = Int(model.totalMs / 60_000)
        return VStack(alignment: .leading, spacing: TVDimens.gapSm) {
            Text(model.t("presetsLabel"))
                .font(FiveMinFont.ui(TVDimens.caption, weight: .medium))
                .foregroundStyle(FiveMinColor.muted)

            HStack(spacing: TVDimens.gapXs) {
                ForEach(model.catalog.presetsMin, id: \.self) { minutes in
                    let active = minutes == presetMin
                    Button("\(minutes)") {
                        model.setPreset(minutes: minutes, sceneId: model.activeSceneId)
                    }
                    .disabled(!model.canEditSetup)
                    .focused($focus, equals: .preset(minutes))
                    .opacity(model.canEditSetup ? 1 : 0.55)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }

            HStack(spacing: TVDimens.gapSm) {
                Button(model.startLabel) {
                    model.toggleStart()
                }
                .focused($focus, equals: .start)

                Button(model.t("reset")) {
                    model.reset()
                }
                .disabled(!model.canReset)
                .focused($focus, equals: .reset)
            }

            HStack(spacing: TVDimens.gapXs) {
                ForEach(model.chipSceneIds, id: \.self) { id in
                    let active = id == model.activeSceneId
                    Button(model.sceneTitle(for: id) ?? id) {
                        model.selectScene(id)
                    }
                    .disabled(!model.canEditSetup)
                    .focused($focus, equals: .scene(id))
                    .opacity(model.canEditSetup ? 1 : 0.55)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: 34 * 21, alignment: .leading)
    }
}
