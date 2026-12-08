import SwiftUI

/// The basic surface. Every block of content on a screen sits in one.
struct Card<Content: View>: View {
    var padding: CGFloat = Space.m
    @ViewBuilder var content: Content
    @Environment(\.theme) private var theme

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous), fallback: theme.card)
    }
}

/// Small icon and title at the top of a card, with an optional trailing view.
struct CardTitle<Trailing: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    @ViewBuilder var trailing: Trailing
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: symbol)
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(title)
                .font(Typography.cardTitle)
                .foregroundStyle(theme.primaryText)
            Spacer(minLength: Space.xs)
            trailing
        }
    }
}

extension CardTitle where Trailing == EmptyView {
    init(title: String, symbol: String, tint: Color) {
        self.init(title: title, symbol: symbol, tint: tint) { EmptyView() }
    }
}

/// A chevron that tells people a card opens something.
struct DisclosureMark: View {
    @Environment(\.theme) private var theme
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(.caption, weight: .semibold))
            .foregroundStyle(theme.tertiaryText)
            .accessibilityHidden(true)
    }
}

/// Section label above a group of cards.
struct GroupLabel: View {
    let title: String
    @Environment(\.theme) private var theme
    var body: some View {
        Text(title)
            .font(Typography.sectionTitle)
            .foregroundStyle(theme.primaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Space.s)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Removes the default blue tint and press dimming from tappable cards,
/// and gives them a small press-in instead. (Glass cards also get the
/// system's own touch response on iOS 26 through `interactive`.)
struct CardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}
