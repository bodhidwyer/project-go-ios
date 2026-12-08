import SwiftUI

/// Semantic colours. Screens never use raw hex values; they ask the theme.
///
/// Themes change more than an accent: each has its own canvas, sheet and
/// chart treatment. `Signal` is a saturated colour-field theme, `Night` and
/// `Paper` are the quiet defaults, and `Focus` strips colour back to a single
/// accent for people who find colour noisy.
struct Theme: Identifiable, Equatable, Sendable {
    enum ID: String, CaseIterable, Codable, Sendable {
        case night, paper, signal, focus
    }

    enum ChartStyle: Sendable { case solidBars, outlinedBars }

    let id: ID
    let name: String
    let colorScheme: ColorScheme

    /// The full-bleed background behind the hero area.
    let canvas: Color
    /// The raised sheet that holds secondary content.
    let sheet: Color
    /// Hairlines and inactive track segments.
    let rule: Color

    let primaryText: Color
    let secondaryText: Color
    /// Text drawn directly on `canvas` (differs from primaryText in Signal).
    let canvasText: Color
    let canvasSecondaryText: Color

    let activity: Color
    let hydration: Color
    let highlight: Color
    let success: Color
    let warning: Color
    /// Text and icons drawn on top of `activity` or `hydration` fills.
    let onAccent: Color

    let chartStyle: ChartStyle

    static func == (lhs: Theme, rhs: Theme) -> Bool { lhs.id == rhs.id }

    static func resolve(_ id: ID) -> Theme {
        switch id {
        case .night: .night
        case .paper: .paper
        case .signal: .signal
        case .focus: .focus
        }
    }

    static let night = Theme(
        id: .night, name: "Night", colorScheme: .dark,
        canvas: Color(hex: 0x0B0B0F), sheet: Color(hex: 0x18181E), rule: Color(hex: 0x2A2A33),
        primaryText: .white, secondaryText: Color(hex: 0x9A9AA6),
        canvasText: .white, canvasSecondaryText: Color(hex: 0x9A9AA6),
        activity: Color(hex: 0xD4FF3A), hydration: Color(hex: 0x4FC3FF), highlight: Color(hex: 0xFF6A3D),
        success: Color(hex: 0x3DDC84), warning: Color(hex: 0xFFB020),
        onAccent: Color(hex: 0x0B0B0F),
        chartStyle: .solidBars
    )

    static let paper = Theme(
        id: .paper, name: "Paper", colorScheme: .light,
        canvas: Color(hex: 0xF3F1EA), sheet: .white, rule: Color(hex: 0xE2DFD5),
        primaryText: Color(hex: 0x111114), secondaryText: Color(hex: 0x6B6A70),
        canvasText: Color(hex: 0x111114), canvasSecondaryText: Color(hex: 0x6B6A70),
        // Volt doesn't read on white, so Paper uses a deep field green for activity.
        activity: Color(hex: 0x1F7A3A), hydration: Color(hex: 0x0870B8), highlight: Color(hex: 0xE5482A),
        success: Color(hex: 0x1F9D55), warning: Color(hex: 0xB86E00),
        onAccent: .white,
        chartStyle: .solidBars
    )

    static let signal = Theme(
        id: .signal, name: "Signal", colorScheme: .dark,
        canvas: Color(hex: 0x2B2CF5), sheet: Color(hex: 0xF6F5F0), rule: Color(hex: 0x5557FF),
        primaryText: Color(hex: 0x101014), secondaryText: Color(hex: 0x66656D),
        canvasText: .white, canvasSecondaryText: Color.white.opacity(0.72),
        activity: Color(hex: 0xF2FF5C), hydration: Color(hex: 0x8FE3FF), highlight: Color(hex: 0xFFA47E),
        success: Color(hex: 0x3DDC84), warning: Color(hex: 0xFFB020),
        onAccent: Color(hex: 0x0B0B0F),
        chartStyle: .solidBars
    )

    static let focus = Theme(
        id: .focus, name: "Focus", colorScheme: .dark,
        canvas: .black, sheet: Color(hex: 0x141414), rule: Color(hex: 0x2B2B2B),
        primaryText: Color(hex: 0xEDEDED), secondaryText: Color(hex: 0x8C8C8C),
        canvasText: Color(hex: 0xEDEDED), canvasSecondaryText: Color(hex: 0x8C8C8C),
        activity: Color(hex: 0xEDEDED), hydration: Color(hex: 0xB8B8B8), highlight: Color(hex: 0xEDEDED),
        success: Color(hex: 0xEDEDED), warning: Color(hex: 0xEDEDED),
        onAccent: .black,
        chartStyle: .outlinedBars
    )

    static let all: [Theme] = ID.allCases.map(resolve)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue: Theme = .night
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension Theme {
    // Variants for content sitting on the sheet rather than the canvas.
    // Signal's canvas accents are pastel so they read on a saturated blue
    // field; on its light sheet they wash out, so the sheet gets deeper ones.

    var sheetActivity: Color { id == .signal ? Color(hex: 0x2B2CF5) : activity }
    var sheetHydration: Color { id == .signal ? Color(hex: 0x0A6FD6) : hydration }
    var sheetHighlight: Color { id == .signal ? Color(hex: 0xC2410C) : highlight }
    var sheetRule: Color { id == .signal ? Color(hex: 0xE4E2DA) : rule }
    /// Label colour on a filled sheet accent.
    var sheetOnAccent: Color { id == .signal ? .white : onAccent }
}
