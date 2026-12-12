import SwiftUI

/// The small "PLUS" tag next to a locked feature's title.
struct PlusBadge: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("PLUS")
            .font(.app(.caption2, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(theme.onAccent)
            .padding(.horizontal, Space.xs)
            .padding(.vertical, 3)
            .background(theme.plusAccent, in: Capsule())
            .accessibilityLabel("Stride Plus")
    }
}

/// An SF Symbol in a soft tinted rounded square.
struct FeatureGlyph: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// What a locked screen shows instead of its Plus content: what the
/// feature does and one button that opens the paywall on it.
struct PlusLockedCard: View {
    let feature: PlusFeature
    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme

    var body: some View {
        Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .center, spacing: Space.s) {
                    FeatureGlyph(symbol: feature.symbol, tint: theme.plusAccent, size: 44)
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        PlusBadge()
                        Text(feature.title)
                            .font(Typography.cardTitle)
                            .foregroundStyle(theme.primaryText)
                    }
                }
                Text(feature.blurb)
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Unlock with Plus") { services.plus.present(feature) }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.plusAccent))
            }
        }
    }
}

extension View {
    /// Shows the view when Plus is unlocked and a `PlusLockedCard` for
    /// `feature` when it isn't.
    func plusGated(_ feature: PlusFeature) -> some View {
        modifier(PlusGate(feature: feature))
    }
}

private struct PlusGate: ViewModifier {
    let feature: PlusFeature
    @Environment(FeatureServices.self) private var services

    @ViewBuilder
    func body(content: Content) -> some View {
        if services.plus.isUnlocked {
            content
        } else {
            PlusLockedCard(feature: feature)
        }
    }
}
