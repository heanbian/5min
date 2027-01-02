import SwiftUI
import UIKit

/// Design tokens mirrored from Android `FiveMinColors` / `FiveMinDimens` (5min-web/css/app.css).

/// Plus Jakarta Sans — Latin UI；缺字时系统回退到中日韩字体。
/// Sizes scale with Dynamic Type via `relativeTo:`.
enum FiveMinFont {
    static func ui(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        relativeTo style: Font.TextStyle? = nil
    ) -> Font {
        Font.custom(
            postScriptName(for: weight),
            size: size,
            relativeTo: style ?? textStyle(for: size)
        )
    }

    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<13: return .caption
        case ..<14: return .footnote
        case ..<15: return .subheadline
        case ..<17: return .body
        case ..<19: return .callout
        case ..<21: return .title3
        case ..<24: return .title2
        case ..<28: return .title
        default: return .largeTitle
        }
    }

    private static func postScriptName(for weight: Font.Weight) -> String {
        switch weight {
        case .bold, .heavy, .black:
            return "PlusJakartaSans-Bold"
        case .semibold:
            return "PlusJakartaSans-SemiBold"
        case .medium:
            return "PlusJakartaSans-Medium"
        default:
            return "PlusJakartaSans-Regular"
        }
    }
}

enum FiveMinColor {
    static let brand = Color(hex: 0x2F9A68)
    static let brandStrong = Color(hex: 0x248556)
    static let brandLift = Color(hex: 0x36A872)
    static let warn = Color(hex: 0xC9862D)
    static let danger = Color(hex: 0xD2554A)

    static let brandSoft = Color(light: 0xE5F5EC, dark: 0x1A2E24)
    static let bg = Color(light: 0xEEF6F1, dark: 0x121816)
    static let bg2 = Color(light: 0xF2F5F3, dark: 0x171C19)
    static let bgBottom = Color(light: 0xF4F8F5, dark: 0x1A1F1C)
    static let glow = Color(light: 0xDFF0E6, dark: 0x1C2822)
    static let surface = Color(light: 0xFFFFFF, dark: 0x232A26)
    static let ink = Color(light: 0x1C2822, dark: 0xE8EEEA)
    /// Body / reading copy — darker than muted, aligned with 5min-web `--text`.
    static let text = Color(light: 0x2A3831, dark: 0xDCE4DF)
    static let muted = Color(light: 0x55645C, dark: 0x9AA89F)
    static let line = Color(light: 0xD3E2D9, dark: 0x2F3A34)
    static let ghostBg = Color(light: 0xE8ECEA, dark: 0x2A302C)
    static let ghostInk = Color(light: 0x6B7570, dark: 0xA8B2AC)
    static let ghostLine = Color(light: 0xD5DBD7, dark: 0x3A433E)
    static let ring = Color(light: 0xCFE0D6, dark: 0x35423B)
    static let warnSoft = Color(light: 0xFFF6E8, dark: 0x2E2618)
    static let warnGlow = Color(light: 0xFFE9C8, dark: 0x3A2F1A)
    static let warnBottom = Color(light: 0xFFFAF2, dark: 0x241E14)
    static let dangerSoft = Color(light: 0xFFEFED, dark: 0x2E1C1A)
    static let dangerGlow = Color(light: 0xFFD7D2, dark: 0x3A221E)
    static let dangerBottom = Color(light: 0xFFF7F6, dark: 0x241816)

    // MARK: Records — colour theory (analogous mint + warm complementary overtime)

    /// Cool mint page wash (analogous to brand, lower chroma than home glow).
    static let recordsBg = Color(light: 0xF0F5F2, dark: 0x121816)
    static let recordsBgMid = Color(light: 0xF5F8F6, dark: 0x171C19)
    static let recordsBgBottom = Color(light: 0xF8FAF9, dark: 0x1A1F1C)
    /// Stats wash — soft brand analogous, enough value contrast for white-ish figures.
    static let recordsStatWash = Color(light: 0xE3F2EA, dark: 0x1C2C24)
    /// Insight wash — cooler / greyer than stats so sections read apart.
    static let recordsInsightWash = Color(light: 0xEAF3EE, dark: 0x1A2822)
    /// Figure / metric ink — deeper brand for WCAG-friendly contrast on wash.
    static let recordsFigure = Color(light: 0x1A6B4A, dark: 0x6BCF9A)
    /// Section kicker on brand insights (higher chroma than muted).
    static let recordsAccent = Color(light: 0x248556, dark: 0x5FBF8E)
    /// Warm complementary band for overtime (split-comp to green ≈ amber).
    static let recordsWarnWash = Color(light: 0xFFF3E4, dark: 0x2C2418)
    static let recordsWarnAccent = Color(light: 0xB87420, dark: 0xE0A85A)
}

enum FiveMinDimens {
    /// Compact controls: 8 = φ-adjacent half of 16, and a clean 2× spaceTiny.
    static let radiusSm: CGFloat = 8
    /// Primary CTA / scene field. 14 sits between Fibonacci 13 and the 52pt control height / φ.
    static let radius: CGFloat = 14
    /// Cards and grouped surfaces — Fibonacci 13, matching spaceSm.
    static let radiusCard: CGFloat = 13
    /// Logo tile. Same as radiusSm so the mark and compact controls share one corner.
    static let radiusLogo: CGFloat = 8
    /// Sheet / dialog corner (iOS system ≈ 28)
    static let radiusDialog: CGFloat = 28
    /// Bottom sheet presentation chrome
    static let radiusSheet: CGFloat = 28
    /// Primary CTA height (Start / Reset) — above 44pt min target.
    static let controlH: CGFloat = 52
    static let fieldH: CGFloat = 52
    /// Secondary control (scene menu) — iOS 44pt minimum.
    static let secondaryControlH: CGFloat = 44
    static let rowH: CGFloat = 44
    /// 筛选胶囊 / 快捷分钟芯片高度 — readable and closer to the 44pt comfort target.
    static let chipH: CGFloat = 40
    static let filterChipH: CGFloat = 40
    /// Suggested scene chips — same height as other chips for a single rhythm.
    static let suggestedChipH: CGFloat = 40
    /// Compact list / chip minimum comfortable tap (iOS 44pt).
    static let tap: CGFloat = 44
    static let chipRadius: CGFloat = 18
    /// Horizontal page inset = spaceMd (21), so the page grid matches the vertical stack.
    static let padX: CGFloat = 21
    /// Fibonacci / φ stack (数学之美): 4 · 8 · 13 · 21 · 34
    /// Home: major siblings = spaceMd; dial↔cue = spaceSm; control clusters = spaceXs/controlGap.
    static let spaceTiny: CGFloat = 4
    static let spaceXs: CGFloat = 8
    static let spaceSm: CGFloat = 13
    static let spaceMd: CGFloat = 21
    static let spaceLg: CGFloat = 34
    static let padY: CGFloat = 13
    static let padBody: CGFloat = 13
    /// Dial ↔ cue (alias of spaceSm).
    static let stageGap: CGFloat = 13
    /// Buttons ↔ scene cluster (alias of spaceSm).
    static let sectionGap: CGFloat = 13
    static let listSectionGap: CGFloat = 13
    static let controlGap: CGFloat = 8
    static let dialSize: CGFloat = 260
    static let topbarH: CGFloat = 44
    static let logoSize: CGFloat = 32
    /// Product type scale (pt at default Dynamic Type).
    static let fsCaption: CGFloat = 13
    static let fsUi: CGFloat = 15
    static let fsBody: CGFloat = 16
    static let fsTitle: CGFloat = 17
    static let fsHeading: CGFloat = 22
    static let fsDisplay: CGFloat = 28
    /// Ring stroke as a fraction of dial diameter (1/16) — geometric, not an ad-hoc 8.5/120.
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
    /// Prefer system adaptive tabs on iPad / large Duo / Mac windows.
    func fiveMinAdaptiveTabs() -> some View {
        #if os(tvOS)
        self
        #else
        self.tabViewStyle(.sidebarAdaptable)
        #endif
    }
}

// MARK: - Adaptive Color helpers

private extension Color {
    init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    init(light: UInt32, dark: UInt32) {
        self.init(
            uiColor: UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                let r = CGFloat((hex >> 16) & 0xFF) / 255
                let g = CGFloat((hex >> 8) & 0xFF) / 255
                let b = CGFloat(hex & 0xFF) / 255
                return UIColor(red: r, green: g, blue: b, alpha: 1)
            }
        )
    }
}
