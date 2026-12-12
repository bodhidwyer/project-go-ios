import SwiftUI

/// Spacing on a 4pt grid. Named by role, not size, so changing the rhythm
/// later doesn't mean renaming every call site.
enum Space {
    static let hairline: CGFloat = 1
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let s: CGFloat = 12
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
    /// Horizontal page margin.
    static let page: CGFloat = 20
}

enum Radius {
    static let chip: CGFloat = 10
    static let control: CGFloat = 14
    /// Cards on the canvas.
    static let card: CGFloat = 22
    /// The big sheet that rises over the canvas.
    static let sheet: CGFloat = 32
}

/// The app typeface. Geist (Vercel, SIL Open Font License, the licence sits
/// next to the files in Resources/Fonts) in four weights. Every helper
/// scales with Dynamic Type through `relativeTo:`; if the font files are
/// missing the system font stands in, so nothing breaks.
enum AppTypeface {
    static func name(for weight: Font.Weight) -> String {
        switch weight {
        case .bold, .heavy, .black: "Geist-Bold"
        case .semibold: "Geist-SemiBold"
        case .medium: "Geist-Medium"
        default: "Geist-Regular"
        }
    }

    /// Point sizes of the text styles at the default Dynamic Type size.
    static func pointSize(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline: 17
        case .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        default: 17
        }
    }
}

extension Font {
    /// The app font at a text style. Headlines default to semibold, like
    /// the system font does.
    static func app(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> Font {
        let resolved = weight ?? (style == .headline ? .semibold : .regular)
        return .custom(AppTypeface.name(for: resolved), size: AppTypeface.pointSize(style), relativeTo: style)
    }

    /// The app font at a fixed size, for numbers drawn inside rings and
    /// tiles that are already sized to their container.
    static func app(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom(AppTypeface.name(for: weight), fixedSize: size)
    }

    /// A large size that still follows Dynamic Type, scaled from `style`.
    static func app(scaled size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom(AppTypeface.name(for: weight), size: size, relativeTo: style)
    }
}

/// Type scale. Everything is set in Geist. Numbers use tabular figures so a
/// count doesn't jitter as it ticks up. Every style is built on a text style
/// or a scaled size so Dynamic Type scales it.
enum Typography {
    /// The biggest number on a screen (a score on its detail page).
    static func hero(_ size: CGFloat = 64) -> Font {
        .app(size: size, weight: .semibold).monospacedDigit()
    }
    /// The number inside a score ring.
    static func ringValue(_ size: CGFloat) -> Font {
        .app(size: size, weight: .semibold).monospacedDigit()
    }
    /// Giant type: the one number a screen is about, e.g. today's steps.
    /// Scales with Dynamic Type from the large title.
    static func giant(_ size: CGFloat = 64) -> Font {
        .app(scaled: size, weight: .bold).monospacedDigit()
    }
    /// Card numbers like "7,842" or "7h 12m".
    static let metric = Font.app(.title2, weight: .semibold).monospacedDigit()
    static let metricSmall = Font.app(.title3, weight: .semibold).monospacedDigit()
    static let screenTitle = Font.app(.largeTitle, weight: .bold)
    static let sectionTitle = Font.app(.title3, weight: .semibold)
    static let cardTitle = Font.app(.subheadline, weight: .semibold)
    static let body = Font.app(.body)
    static let label = Font.app(.subheadline)
    static let caption = Font.app(.caption, weight: .medium)
    static let micro = Font.app(.caption2, weight: .semibold)
}

enum Motion {
    /// Data arriving: progress bars, water level, counts.
    static let settle = Animation.spring(response: 0.55, dampingFraction: 0.86)
    /// Direct manipulation feedback: buttons, chips, toggles.
    static let press = Animation.spring(response: 0.25, dampingFraction: 0.7)
    /// Content swapping in place (range changes on charts).
    static let swap = Animation.easeInOut(duration: 0.28)
    /// Rings, bars and big numbers filling up from empty. Slow enough that
    /// the count is readable on the way up.
    static let fill = Animation.spring(response: 1.1, dampingFraction: 0.88)
    /// Cards and sections arriving on a screen.
    static let rise = Animation.spring(response: 0.62, dampingFraction: 0.84)
    /// A selection moving from one option to another.
    static let glide = Animation.spring(response: 0.4, dampingFraction: 0.8)
    /// Small things landing: medals, ticks, grid cells. The one place a
    /// visible bounce is allowed.
    static let pop = Animation.spring(response: 0.45, dampingFraction: 0.62)

    /// The start delay for the nth item of a cascade. Capped, so the last
    /// card on a long screen doesn't wait around.
    static func stagger(_ index: Int, step: Double = 0.05, cap: Double = 0.45) -> Double {
        min(Double(max(index, 0)) * step, cap)
    }

    /// Returns `nil` (no animation) when Reduce Motion is on, so callers can
    /// write `withAnimation(Motion.resolve(.settle, reduceMotion))`.
    static func resolve(_ animation: Animation, _ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
