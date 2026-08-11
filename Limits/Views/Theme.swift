import SwiftUI

/// F1 telemetry cockpit theme. The app intentionally ignores the system
/// light/dark setting to keep a single, consistent instrument-panel look —
/// an explicit exception, chosen deliberately for this app's identity.
///
/// Structural chrome (headers, dividers, selection fills) uses `accent` —
/// an amber borrowed from endurance-racing pit boards, which run amber
/// signage at night because it's easier on eyes than saturated red/white
/// over long stints. `critical` is reserved for the redline: the ≥85% gauge
/// state, destructive actions, and error text — so when red does appear,
/// it actually means something instead of being ambient wallpaper.
enum Theme {
    static let carbonBlack = Color(red: 0x0A / 255, green: 0x0A / 255, blue: 0x0C / 255)
    static let panelGraphite = Color(red: 0x16 / 255, green: 0x16 / 255, blue: 0x1A / 255)
    static let hairline = Color(red: 0x2A / 255, green: 0x2A / 255, blue: 0x2F / 255)
    static let accent = Color(red: 0xB8 / 255, green: 0x75 / 255, blue: 0x2B / 255)
    /// Brighter amber for small readable text (section labels, section
    /// titles) — `accent` alone is tuned for large fills; this pops more at
    /// placard sizes while staying in the same warm family.
    static let accentText = Color(red: 0xE8 / 255, green: 0xA3 / 255, blue: 0x3D / 255)
    static let critical = Color(red: 0xE1 / 255, green: 0x06 / 255, blue: 0x00 / 255)
    /// Brighter red for small readable text (error messages, destructive
    /// button labels) — `critical` alone sits under WCAG AA (~4:1) at those
    /// sizes; this reaches ~5.5:1 while still reading unambiguously as "red".
    static let criticalText = Color(red: 0xFF / 255, green: 0x3B / 255, blue: 0x30 / 255)
    static let flagGreen = Color(red: 0x00 / 255, green: 0xD2 / 255, blue: 0x6A / 255)
    static let flagYellow = Color(red: 0xFF / 255, green: 0xD4 / 255, blue: 0x00 / 255)
    static let textPrimary = Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF7 / 255)
    static let textSecondary = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)

    static func flagColor(for percent: Int) -> Color {
        switch percent {
        case ..<60: flagGreen
        case 60..<85: flagYellow
        default: critical
        }
    }

    /// Small-caps technical placard label style ("SESSION", "RESET"...).
    static func placardFont(size: CGFloat = 11) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }

    /// Instrument-panel numerals: tabular monospaced digits.
    static func gaugeFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

extension View {
    /// Uppercase, letter-spaced label treatment shared by all placard text.
    func placardStyle(size: CGFloat = 11, color: Color = Theme.textSecondary) -> some View {
        self
            .font(Theme.placardFont(size: size))
            .tracking(1.4)
            .foregroundStyle(color)
            .textCase(.uppercase)
    }
}
