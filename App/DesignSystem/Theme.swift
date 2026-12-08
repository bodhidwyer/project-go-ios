import SwiftUI

/// Semantic colours. Screens never use raw hex values; they ask the theme.
///
/// One look in a light and a dark version. Colour is saved for data: each
/// metric owns one hue (recovery mint, strain ember, sleep lavender, steps
/// gold, water blue) and everything else is neutral, so a glance at a card
/// tells you what it measures. Light versions of each hue are darker so
/// they pass contrast on white.
struct Theme: Identifiable, Equatable, Sendable {
    /// Stored in preferences. Raw values keep old saved settings working:
    /// "night" was the old dark default and "paper" the old light one.
    enum ID: String, CaseIterable, Codable, Sendable {
        case system, dark = "night", light = "paper"

        init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = ID(rawValue: raw) ?? .system
        }

        var label: String {
            switch self {
            case .system: "Automatic"
            case .dark: "Dark"
            case .light: "Light"
            }
        }

        /// `nil` follows the system setting.
        var preferredScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .dark: .dark
            case .light: .light
            }
        }
    }

    enum ChartStyle: Sendable { case solidBars, outlinedBars }

    let id: ID
    let colorScheme: ColorScheme

    /// The page background.
    let canvas: Color
    /// Cards that sit on the canvas.
    let card: Color
    /// Controls and wells inside a card.
    let cardRaised: Color
    /// Hairlines and empty ring tracks.
    let rule: Color

    let primaryText: Color
    let secondaryText: Color
    let tertiaryText: Color

    let recovery: Color
    let strain: Color
    let sleep: Color
    /// Steps and walking.
    let activity: Color
    let hydration: Color

    let success: Color
    let warning: Color
    let highlight: Color

    /// Primary button fill and its label.
    let buttonFill: Color
    let onButton: Color

    var name: String { id.label }
    var chartStyle: ChartStyle { .solidBars }

    static func == (lhs: Theme, rhs: Theme) -> Bool { lhs.colorScheme == rhs.colorScheme }

    static func resolve(_ id: ID, systemScheme: ColorScheme = .dark) -> Theme {
        switch id.preferredScheme ?? systemScheme {
        case .light: .light
        default: .dark
        }
    }

    static let dark = Theme(
        id: .dark, colorScheme: .dark,
        canvas: .black, card: Color(hex: 0x131316), cardRaised: Color(hex: 0x1D1D22), rule: Color(hex: 0x2A2A31),
        primaryText: Color(hex: 0xF4F4F6), secondaryText: Color(hex: 0x9C9CA6), tertiaryText: Color(hex: 0x6E6E78),
        recovery: Color(hex: 0x41E0A6), strain: Color(hex: 0xFF8A50), sleep: Color(hex: 0xA597FF),
        activity: Color(hex: 0xF5CD4B), hydration: Color(hex: 0x58B7FF),
        success: Color(hex: 0x41E0A6), warning: Color(hex: 0xFFB547), highlight: Color(hex: 0xFF8A50),
        buttonFill: Color(hex: 0xF4F4F6), onButton: .black
    )

    static let light = Theme(
        id: .light, colorScheme: .light,
        canvas: Color(hex: 0xF2F2F5), card: .white, cardRaised: Color(hex: 0xF1F1F4), rule: Color(hex: 0xE3E3E8),
        primaryText: Color(hex: 0x0F0F12), secondaryText: Color(hex: 0x62626C), tertiaryText: Color(hex: 0x8A8A94),
        recovery: Color(hex: 0x0B8A5E), strain: Color(hex: 0xC4501A), sleep: Color(hex: 0x5A46D6),
        activity: Color(hex: 0x946A00), hydration: Color(hex: 0x0A6CB8),
        success: Color(hex: 0x0B8A5E), warning: Color(hex: 0xA86200), highlight: Color(hex: 0xC4501A),
        buttonFill: Color(hex: 0x0F0F12), onButton: .white
    )

    static let all: [Theme] = [.dark, .light]
}

extension Theme {
    // Names from the first design, kept so older screens and the widgets
    // compile against the new palette without a rewrite of every call site.
    var sheet: Color { card }
    var canvasText: Color { primaryText }
    var canvasSecondaryText: Color { secondaryText }
    var onAccent: Color { colorScheme == .dark ? .black : .white }
    var sheetActivity: Color { activity }
    var sheetHydration: Color { hydration }
    var sheetHighlight: Color { highlight }
    var sheetRule: Color { rule }
    var sheetOnAccent: Color { onAccent }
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
    static let defaultValue: Theme = .dark
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}
