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
    static let control: CGFloat = 16
    /// The big sheet that rises over the canvas.
    static let sheet: CGFloat = 32
}

/// Type scale. Big numbers use the expanded width of SF Pro, which gives the
/// app its voice without shipping a custom font. Every style is built on a
/// text style so Dynamic Type scales it.
enum Typography {
    /// The headline number on Today and Water (e.g. "7,842").
    static func hero(_ size: CGFloat = 76) -> Font {
        .system(size: size, weight: .heavy).width(.expanded).monospacedDigit()
    }
    /// Secondary numbers like "2.03 km".
    static let metric = Font.system(.title2, weight: .bold).width(.expanded).monospacedDigit()
    static let sectionTitle = Font.system(.title3, weight: .bold).width(.expanded)
    static let label = Font.system(.subheadline, weight: .medium)
    static let caption = Font.system(.caption, weight: .medium)
    static let micro = Font.system(.caption2, weight: .semibold).width(.condensed)
}

enum Motion {
    /// Data arriving: progress bars, water level, counts.
    static let settle = Animation.spring(response: 0.55, dampingFraction: 0.86)
    /// Direct manipulation feedback: buttons, chips, toggles.
    static let press = Animation.spring(response: 0.25, dampingFraction: 0.7)
    /// Content swapping in place (range changes on charts).
    static let swap = Animation.easeInOut(duration: 0.28)

    /// Returns `nil` (no animation) when Reduce Motion is on, so callers can
    /// write `withAnimation(Motion.resolve(.settle, reduceMotion))`.
    static func resolve(_ animation: Animation, _ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}
