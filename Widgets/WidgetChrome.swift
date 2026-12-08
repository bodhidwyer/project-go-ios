import SwiftUI
import WidgetKit

/// The widget background: the card colour with a soft glow of the widget's
/// own colour in the top corner. In the tinted and clear Home Screen styles
/// the system removes it and draws its own glass instead.
struct WidgetBackdrop: View {
    let theme: Theme
    let tint: Color

    var body: some View {
        ZStack {
            theme.card
            RadialGradient(
                colors: [tint.opacity(theme.colorScheme == .dark ? 0.28 : 0.13), tint.opacity(0)],
                center: .topTrailing,
                startRadius: 4,
                endRadius: 200
            )
        }
    }
}

/// The small label at the top of a widget: a tinted symbol and a name.
struct WidgetHeader: View {
    let title: String
    let symbol: String
    let tint: Color
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .widgetAccentable()
            Text(title)
                .foregroundStyle(theme.secondaryText)
        }
        .font(Typography.micro)
        .lineLimit(1)
    }
}

extension View {
    /// Widgets follow the Home Screen's appearance rather than the app's
    /// own setting, so a dark widget never sits on a light Home Screen.
    func widgetTheme(_ scheme: ColorScheme, tint: (Theme) -> Color) -> some View {
        let theme = Theme.resolve(.system, systemScheme: scheme)
        return environment(\.theme, theme)
            .containerBackground(for: .widget) { WidgetBackdrop(theme: theme, tint: tint(theme)) }
    }
}

enum WidgetFormat {
    /// "7.8k", "12k" for the small round faces.
    static func compact(_ value: Double) -> String {
        if value >= 10_000 { return "\((value / 1_000).formatted(.number.precision(.fractionLength(0))))k" }
        if value >= 1_000 { return "\((value / 1_000).formatted(.number.precision(.fractionLength(1))))k" }
        return "\(Int(value))"
    }

    static func score(_ value: Int?) -> String {
        value.map(String.init) ?? "–"
    }
}
