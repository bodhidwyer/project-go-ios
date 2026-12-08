import SwiftUI

/// Full-width call to action. Label colour comes from the theme's
/// `onAccent`, which each theme picks for contrast against its accents.
struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color
    /// Overrides the theme's `onAccent`, for buttons on the sheet.
    var label: Color? = nil
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, weight: .bold))
            .foregroundStyle(label ?? theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(tint.opacity(isEnabled ? 1 : 0.4), in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// Compact pill for quick actions such as "+250 ml".
struct ChipButtonStyle: ButtonStyle {
    var tint: Color
    var isSelected = true
    var label: Color? = nil
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, weight: .bold).monospacedDigit())
            .padding(.horizontal, Space.m)
            .frame(minHeight: 44)
            .foregroundStyle(isSelected ? (label ?? theme.onAccent) : tint)
            .background(
                Capsule().fill(isSelected ? tint : tint.opacity(0.14))
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}
