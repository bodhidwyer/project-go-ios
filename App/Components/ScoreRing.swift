import SwiftUI

/// The three daily scores and how each is drawn.
enum ScoreKind: String, CaseIterable, Identifiable, Hashable {
    case sleep, recovery, strain
    var id: String { rawValue }

    var title: String {
        switch self {
        case .sleep: "Sleep"
        case .recovery: "Recovery"
        case .strain: "Strain"
        }
    }

    var symbol: String {
        switch self {
        case .sleep: "moon.fill"
        case .recovery: "bolt.heart.fill"
        case .strain: "flame.fill"
        }
    }

    func tint(_ theme: Theme) -> Color {
        switch self {
        case .sleep: theme.sleep
        case .recovery: theme.recovery
        case .strain: theme.strain
        }
    }
}

/// A 0 to 100 score as a ring with the number in the middle. With no value
/// it draws an empty track and a dash.
struct ScoreRing: View {
    let value: Int?
    let tint: Color
    var lineWidth: CGFloat = 9
    var valueSize: CGFloat = 26
    /// Shown under the number, inside the ring (e.g. "%").
    var unit: String? = "%"

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(theme.rule, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: shown)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value.map(String.init) ?? "–")
                    .font(Typography.ringValue(valueSize))
                    .foregroundStyle(theme.primaryText)
                    .contentTransition(.numericText(value: Double(value ?? 0)))
                if let unit, value != nil {
                    Text(unit)
                        .font(.system(size: valueSize * 0.45, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .padding(lineWidth)
        }
        .padding(lineWidth / 2)
        .onAppear { animate() }
        .onChange(of: value) { _, _ in animate() }
    }

    private func animate() {
        let target = Double(value ?? 0) / 100
        withAnimation(reduceMotion ? nil : .spring(response: 0.9, dampingFraction: 0.85)) { shown = target }
    }
}

/// A ring with its label underneath, as used in the row on Today.
struct LabelledScoreRing: View {
    let kind: ScoreKind
    let value: Int?
    /// Short status under the label, e.g. "Learning" or "Optimal".
    let caption: String
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 92

    var body: some View {
        VStack(spacing: Space.xs) {
            ScoreRing(value: value, tint: kind.tint(theme), lineWidth: 8, valueSize: size * 0.28)
                .frame(width: size, height: size)
            VStack(spacing: 1) {
                Text(kind.title)
                    .font(Typography.cardTitle)
                    .foregroundStyle(theme.primaryText)
                Text(caption)
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue(value.map { "\($0) percent, \(caption)" } ?? caption)
        .accessibilityHint("Opens \(kind.title.lowercased()) details")
    }
}

/// A thin capsule progress bar, used where a ring would be too much.
struct ProgressCapsule: View {
    let fraction: Double
    let tint: Color
    var height: CGFloat = 6
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.rule)
                Capsule().fill(tint)
                    .frame(width: max(height, proxy.size.width * min(max(fraction, 0), 1)))
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? nil : Motion.settle, value: fraction)
        .accessibilityHidden(true)
    }
}
