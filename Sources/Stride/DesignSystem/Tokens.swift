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

/// Type scale. Avenir Next gives Stride a clearer, more editorial voice than
/// the default SF face while keeping the roomy numerals easy to scan. The
/// font is built into iOS, so there is no downloaded font or extra app weight.
/// Every custom style remains tied to a Dynamic Type text style.
enum Typography {
    private static func face(_ weight: String, size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom("AvenirNext-\(weight)", size: size, relativeTo: style)
    }

    /// The biggest number on a screen (a score on its detail page).
    static func hero(_ size: CGFloat = 64) -> Font {
        face("DemiBold", size: size, relativeTo: .largeTitle).monospacedDigit()
    }
    /// The number inside a score ring.
    static func ringValue(_ size: CGFloat) -> Font {
        face("DemiBold", size: size, relativeTo: .title).monospacedDigit()
    }
    /// Card numbers like "7,842" or "7h 12m".
    static let metric = face("DemiBold", size: 22, relativeTo: .title2).monospacedDigit()
    static let metricSmall = face("DemiBold", size: 20, relativeTo: .title3).monospacedDigit()
    static let screenTitle = face("Bold", size: 34, relativeTo: .largeTitle)
    static let sectionTitle = face("DemiBold", size: 20, relativeTo: .title3)
    static let cardTitle = face("DemiBold", size: 15, relativeTo: .subheadline)
    static let body = face("Regular", size: 17, relativeTo: .body)
    static let label = face("Medium", size: 15, relativeTo: .subheadline)
    static let caption = face("Medium", size: 12, relativeTo: .caption)
    static let micro = face("DemiBold", size: 11, relativeTo: .caption2)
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
