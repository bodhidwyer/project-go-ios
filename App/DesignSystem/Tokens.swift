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

/// Type scale. Numbers use SF Pro Rounded so scores and counts feel soft and
/// readable at a glance; words stay in the default SF Pro. Every style is
/// built on a text style or a scaled size so Dynamic Type scales it.
enum Typography {
    /// The biggest number on a screen (a score on its detail page).
    static func hero(_ size: CGFloat = 64) -> Font {
        .system(size: size, weight: .semibold, design: .rounded).monospacedDigit()
    }
    /// The number inside a score ring.
    static func ringValue(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded).monospacedDigit()
    }
    /// Card numbers like "7,842" or "7h 12m".
    static let metric = Font.system(.title2, design: .rounded, weight: .semibold).monospacedDigit()
    static let metricSmall = Font.system(.title3, design: .rounded, weight: .semibold).monospacedDigit()
    static let screenTitle = Font.system(.largeTitle, weight: .bold)
    static let sectionTitle = Font.system(.title3, weight: .semibold)
    static let cardTitle = Font.system(.subheadline, weight: .semibold)
    static let body = Font.system(.body)
    static let label = Font.system(.subheadline, weight: .regular)
    static let caption = Font.system(.caption, weight: .medium)
    static let micro = Font.system(.caption2, weight: .semibold)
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
