import SwiftUI

struct RootTabView: View {
    @Environment(TimerViewModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var privacyChecked = false
    /// Local tab selection avoids Catalyst crashes from binding TabView straight into Observation.
    @State private var selectedTab = 1

    var body: some View {
        let isRTL = PlatformDisplay.isRTL(locale: model.locale)
        Group {
            if !model.privacyAccepted {
                // Dedicated consent surface (no timer UI behind) — aligned with Harmony / MP.
                privacyGate
            } else {
                TabView(selection: $selectedTab) {
                    Tab(model.t("tabRecords"), systemImage: "list.bullet", value: 0) {
                        RecordsView()
                    }
                    Tab(model.t("tabHome"), systemImage: "house.fill", value: 1) {
                        TimerView()
                    }
                    Tab(model.t("tabMine"), systemImage: "person.fill", value: 2) {
                        MineView()
                    }
                }
                .fiveMinAdaptiveTabs()
                .tint(FiveMinColor.brandStrong)
            }
        }
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
        // Cap readable width on iPad / Mac / Duo inner display without locking phone outer display.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            selectedTab = model.selectedTab
        }
        .onChange(of: selectedTab) { _, newValue in
            if model.selectedTab != newValue {
                model.selectedTab = newValue
            }
            if newValue == 0 {
                model.recordsEpoch += 1
            } else if newValue == 1 {
                model.consumePendingScene()
                model.refreshTodayStats()
                model.refreshSuggested()
                model.refreshInAppNudge()
            }
        }
        .onChange(of: model.selectedTab) { _, newValue in
            if selectedTab != newValue {
                selectedTab = newValue
            }
        }
    }

    private var privacyGate: some View {
        ZStack {
            LinearGradient(
                colors: [FiveMinColor.bg, FiveMinColor.bg2, FiveMinColor.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: FiveMinDimens.spaceMd) {
                    HStack(spacing: FiveMinDimens.spaceXs) {
                        Image("Logo")
                            .resizable()
                            .renderingMode(.original)
                            .scaledToFit()
                            .frame(width: privacyLogo, height: privacyLogo)
                            .clipShape(RoundedRectangle(cornerRadius: FiveMinDimens.radiusLogo, style: .continuous))
                            .accessibilityHidden(true)
                        Text(model.t("brandTitle"))
                            .font(FiveMinFont.ui(privacyTitleSize, weight: .semibold))
                            .foregroundStyle(FiveMinColor.ink)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)

                    VStack(alignment: .leading, spacing: FiveMinDimens.spaceSm) {
                        Text(model.t("privacyTitle"))
                            .font(FiveMinFont.ui(privacyHeadingSize, weight: .semibold))
                            .foregroundStyle(FiveMinColor.ink)

                        Text(model.t("privacyMessage"))
                            .font(FiveMinFont.ui(privacyBodySize))
                            .foregroundStyle(FiveMinColor.text)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            privacyChecked.toggle()
                        } label: {
                            Label {
                                Text(model.t("privacyCheckLabel"))
                                    .font(FiveMinFont.ui(privacyBodySize))
                                    .foregroundStyle(FiveMinColor.ink)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } icon: {
                                Image(systemName: privacyChecked ? "checkmark.circle.fill" : "circle")
                                    .font(.title2)
                                    .foregroundStyle(privacyChecked ? FiveMinColor.brand : FiveMinColor.muted)
                                    .symbolRenderingMode(.hierarchical)
                            }
                        }
                        .buttonStyle(.plain)
                        .frame(minHeight: FiveMinDimens.rowH)
                        .accessibilityAddTraits(privacyChecked ? [.isButton, .isSelected] : .isButton)

                        HStack(spacing: FiveMinDimens.spaceXs) {
                            Button(model.t("privacyLink")) {
                                openTrusted("https://5min.chat/privacy.html")
                            }
                            .buttonStyle(.borderless)
                            .font(FiveMinFont.ui(privacyBodySize, weight: .medium))
                            .foregroundStyle(FiveMinColor.brandStrong)

                            Button(model.t("termsLink")) {
                                openTrusted("https://5min.chat/terms.html")
                            }
                            .buttonStyle(.borderless)
                            .font(FiveMinFont.ui(privacyBodySize, weight: .medium))
                            .foregroundStyle(FiveMinColor.brandStrong)
                        }
                        .padding(.top, FiveMinDimens.spaceTiny)

                        Button {
                            guard privacyChecked else { return }
                            model.acceptPrivacy()
                        } label: {
                            Text(model.t("privacyAgree"))
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!privacyChecked)
                        .opacity(privacyChecked ? 1 : 0.55)
                        .padding(.top, FiveMinDimens.spaceTiny)
                        .accessibilityHint(privacyChecked ? "" : model.t("privacyCheckLabel"))

                        #if !os(visionOS)
                        Button(model.t("privacyDisagree")) {
                            exit(0)
                        }
                        .buttonStyle(.plain)
                        .font(FiveMinFont.ui(privacyBodySize, weight: .medium))
                        .foregroundStyle(FiveMinColor.muted)
                        .frame(maxWidth: .infinity, minHeight: FiveMinDimens.rowH)
                        #endif

                        Text(model.t("privacyFooter"))
                            .font(FiveMinFont.ui(privacyFooterSize))
                            .foregroundStyle(FiveMinColor.muted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, FiveMinDimens.spaceTiny)
                    }
                    .padding(.horizontal, FiveMinDimens.spaceMd)
                    .padding(.vertical, FiveMinDimens.spaceMd)
                    #if os(visionOS)
                    .frame(maxWidth: 420)
                    #else
                    .frame(maxWidth: 360)
                    #endif
                    .background(FiveMinColor.surface)
                    .clipShape(
                        RoundedRectangle(cornerRadius: FiveMinDimens.radiusDialog, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: FiveMinDimens.radiusDialog, style: .continuous)
                            .stroke(FiveMinColor.line, lineWidth: PlatformDisplay.hairline(scale: 2))
                    )
                    .shadow(color: FiveMinColor.ink.opacity(0.10), radius: 20, y: 8)
                }
                .padding(.horizontal, FiveMinDimens.padX)
                .padding(.vertical, FiveMinDimens.spaceLg)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var privacyLogo: CGFloat {
        #if os(visionOS)
        34
        #else
        FiveMinDimens.logoSize
        #endif
    }

    private var privacyTitleSize: CGFloat {
        #if os(visionOS)
        34
        #else
        21
        #endif
    }

    private var privacyHeadingSize: CGFloat {
        #if os(visionOS)
        22
        #else
        20
        #endif
    }

    private var privacyBodySize: CGFloat {
        #if os(visionOS)
        17
        #else
        15
        #endif
    }

    private var privacyFooterSize: CGFloat {
        #if os(visionOS)
        14
        #else
        13
        #endif
    }

    private func openTrusted(_ string: String) {
        guard let url = TrustedURL.parse(string) else { return }
        openURL(url)
    }
}
