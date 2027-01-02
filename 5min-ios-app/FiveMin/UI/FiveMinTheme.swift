import SwiftUI
import UIKit

/// iOS system look: SF Dynamic Type, semantic colors that follow light / dark, 8pt grid.
/// Brand green is the only accent. Appearance is never locked.

/// Dynamic Type text styles aligned with UIKit / SwiftUI defaults.
enum FiveMinFont {
    static func ui(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        relativeTo style: Font.TextStyle? = nil
    ) -> Font {
        Font.system(style ?? textStyle(for: size), design: .default, weight: weight)
    }

    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<12: return .caption2
        case ..<13: return .caption
        case ..<15: return .footnote
        case ..<16: return .subheadline
        case ..<17: return .callout
        case ..<20: return .body
        case ..<22: return .title3
        case ..<28: return .title2
        case ..<34: return .title
        default: return .largeTitle
        }
    }
}

enum FiveMinColor {
    static let brand = Color(uiColor: .systemGreen)
    static let brandStrong = Color(uiColor: .systemGreen)
    static let brandLift = Color(uiColor: .systemMint)
    static let warn = Color(uiColor: .systemOrange)
    static let danger = Color(uiColor: .systemRed)

    static let brandSoft = Color(uiColor: UIColor.systemGreen.withAlphaComponent(0.16))
    static let bg = Color(uiColor: groupedBackground)
    static let bg2 = Color(uiColor: groupedBackground)
    static let bgBottom = Color(uiColor: groupedBackground)
    static let glow = Color(uiColor: groupedBackground)
    static let surface = Color(uiColor: groupedSurface)
    static let ink = Color(uiColor: .label)
    static let text = Color(uiColor: .label)
    static let muted = Color(uiColor: .secondaryLabel)
    static let faint = Color(uiColor: .tertiaryLabel)
    static let line = Color(uiColor: .separator)
    static let ghostBg = Color(uiColor: tertiaryFill)
    static let ghostInk = Color(uiColor: .secondaryLabel)
    static let ghostLine = Color(uiColor: .separator)
    static let ring = Color(uiColor: .tertiaryLabel)
    static let warnSoft = Color(uiColor: UIColor.systemOrange.withAlphaComponent(0.16))
    static let warnGlow = Color(uiColor: groupedBackground)
    static let warnBottom = Color(uiColor: groupedBackground)
    static let dangerSoft = Color(uiColor: UIColor.systemRed.withAlphaComponent(0.16))
    static let dangerGlow = Color(uiColor: groupedBackground)
    static let dangerBottom = Color(uiColor: groupedBackground)

    // MARK: Records — system grouped surfaces; brand / orange for figures.

    static let recordsBg = Color(uiColor: groupedBackground)
    static let recordsBgMid = Color(uiColor: groupedBackground)
    static let recordsBgBottom = Color(uiColor: groupedBackground)
    static let recordsStatWash = Color(uiColor: groupedSurface)
    static let recordsInsightWash = Color(uiColor: groupedSurface)
    static var recordsFigure: Color {
        #if os(visionOS)
        Color.primary
        #else
        Color(uiColor: .systemGreen)
        #endif
    }
    static let recordsAccent = Color(uiColor: .systemGreen)
    static let recordsWarnWash = Color(uiColor: UIColor.systemOrange.withAlphaComponent(0.14))
    static let recordsWarnAccent = Color(uiColor: .systemOrange)

    /// iOS / visionOS grouped canvas. tvOS has no grouped palette; follow light / dark.
    private static var groupedBackground: UIColor {
        #if os(tvOS)
        UIColor { trait in
            trait.userInterfaceStyle == .light
                ? UIColor(white: 0.96, alpha: 1)
                : .black
        }
        #else
        .systemGroupedBackground
        #endif
    }

    private static var groupedSurface: UIColor {
        #if os(tvOS)
        UIColor { trait in
            trait.userInterfaceStyle == .light
                ? .white
                : UIColor(white: 0.14, alpha: 1)
        }
        #else
        .secondarySystemGroupedBackground
        #endif
    }

    private static var tertiaryFill: UIColor {
        #if os(tvOS)
        UIColor { trait in
            trait.userInterfaceStyle == .light
                ? UIColor(white: 0.90, alpha: 1)
                : UIColor(white: 0.22, alpha: 1)
        }
        #else
        .tertiarySystemFill
        #endif
    }
}

enum FiveMinDimens {
    /// Compact controls.
    static let radiusSm: CGFloat = 10
    /// Primary CTA / scene field — iOS continuous control radius.
    static let radius: CGFloat = 12
    /// Cards and grouped surfaces.
    static let radiusCard: CGFloat = 12
    /// Logo tile.
    static let radiusLogo: CGFloat = 8
    /// Sheet / dialog corner (iOS system ≈ 28)
    static let radiusDialog: CGFloat = 28
    /// Bottom sheet presentation chrome
    static let radiusSheet: CGFloat = 28
    /// Primary CTA height (Start / Reset) — above 44pt min target.
    static let controlH: CGFloat = 50
    static let fieldH: CGFloat = 50
    /// Secondary control (scene menu) — iOS 44pt minimum.
    static let secondaryControlH: CGFloat = 44
    static let rowH: CGFloat = 44
    /// Filter / suggested chips — readable, tap area expanded to 44pt.
    static let chipH: CGFloat = 36
    static let filterChipH: CGFloat = 36
    static let suggestedChipH: CGFloat = 36
    /// Compact list / chip minimum comfortable tap (iOS 44pt).
    static let tap: CGFloat = 44
    static let chipRadius: CGFloat = 18
    /// Horizontal page inset — iOS compact 16pt; regular width uses 20pt.
    static let padX: CGFloat = 16
    static let padXRegular: CGFloat = 20

    static func pageInset(_ sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        sizeClass == .regular ? padXRegular : padX
    }
    /// 8pt grid: 4 · 8 · 12 · 16 · 24
    static let spaceTiny: CGFloat = 4
    static let spaceXs: CGFloat = 8
    static let spaceSm: CGFloat = 12
    static let spaceMd: CGFloat = 16
    static let spaceLg: CGFloat = 24
    static let padY: CGFloat = 8
    static let padBody: CGFloat = 16
    /// Dial ↔ cue.
    static let stageGap: CGFloat = 12
    /// Buttons ↔ scene cluster.
    static let sectionGap: CGFloat = 12
    static let listSectionGap: CGFloat = 12
    static let controlGap: CGFloat = 8
    static let dialSize: CGFloat = 260
    static let topbarH: CGFloat = 44
    static let logoSize: CGFloat = 32
    /// Product type scale (pt at default Dynamic Type). Mapped to system text styles.
    static let fsCaption: CGFloat = 13
    static let fsUi: CGFloat = 17
    static let fsBody: CGFloat = 17
    static let fsTitle: CGFloat = 17
    static let fsHeading: CGFloat = 22
    static let fsDisplay: CGFloat = 28
    static let fsLargeTitle: CGFloat = 34
    /// Ring stroke as a fraction of dial diameter (1/16).
    static let dialStrokeRatio: CGFloat = 1.0 / 16.0
}

/// Official-site HTTPS only — aligned with Android / Harmony / mini-program allowlists.
enum TrustedURL {
    static func parse(_ string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              isTrustedHost(host)
        else { return nil }
        return url
    }

    static func isTrustedHost(_ host: String) -> Bool {
        host == "5min.chat" || host == "www.5min.chat" || host.hasSuffix(".5min.chat")
    }
}

// MARK: - Platform / Duo / Mac

/// Display helpers that avoid reading the main screen object (required for iPhone Duo resize / multi-scene).
enum PlatformDisplay {
    /// Hairline width for the current display scale.
    static func hairline(scale: CGFloat) -> CGFloat {
        let s = scale > 0 ? scale : 2
        return 1 / s
    }

    /// App layout RTL — aligned with widget (`ar` / `he` / `fa`).
    static func isRTL(locale: String) -> Bool {
        let tag = locale.lowercased()
        return tag.hasPrefix("ar") || tag.contains("-ar")
            || tag.hasPrefix("he") || tag.hasPrefix("fa")
    }
}

extension View {
    /// Shared inset-grouped list row: system height, full-width hit area.
    func fiveMinListRow() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }

    /// Inset grouped lists: system chrome plus a little room above the floating tab bar.
    func fiveMinGroupedList() -> some View {
        #if os(tvOS)
        self
        #elseif os(visionOS)
        listStyle(.insetGrouped)
            .listSectionSpacing(FiveMinDimens.spaceLg)
            .contentMargins(.horizontal, FiveMinDimens.spaceLg, for: .scrollContent)
            .contentMargins(.vertical, FiveMinDimens.spaceMd, for: .scrollContent)
            .contentMargins(.bottom, FiveMinDimens.spaceLg, for: .scrollContent)
        #else
        listStyle(.insetGrouped)
            .contentMargins(.bottom, FiveMinDimens.spaceLg, for: .scrollContent)
        #endif
    }

    /// Prefer system adaptive tabs on iPad / large Duo / Mac windows.
    func fiveMinAdaptiveTabs() -> some View {
        #if os(tvOS)
        self
        #else
        self.tabViewStyle(.sidebarAdaptable)
        #endif
    }

    /// Filled system CTA — follows Dynamic Type and light / dark.
    func fiveMinProminentButton() -> some View {
        buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(FiveMinColor.brand)
    }

    /// Gray / bordered system secondary action.
    func fiveMinBorderedButton() -> some View {
        buttonStyle(.bordered)
            .controlSize(.large)
            .tint(FiveMinColor.muted)
    }
}
