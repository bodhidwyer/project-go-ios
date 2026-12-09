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

/// A 0 to 100 score as a ring with the number in the middle. The arc fills
/// with a soft gradient and a lit tip, and the number counts up with it.
/// With no value it draws a faint track and a dash.
struct ScoreRing: View {
    let value: Int?
    let tint: Color
    var lineWidth: CGFloat = 9
    var valueSize: CGFloat = 26
    /// Shown after the number, smaller (e.g. "%").
    var unit: String? = "%"
    /// Off for widgets, which render once and can't animate.
    var animated = true
    /// Wait this long before the first fill, so a row of rings can fill one
    /// after another, even when the scores arrive after the screen has
    /// appeared. Later changes start straight away.
    var delay: Double = 0

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0
    @State private var hasFilled = false

    var body: some View {
        let progress = animated ? shown : Double(value ?? 0) / 100
        ZStack {
            Circle()
                .stroke(tint.opacity(theme.colorScheme == .dark ? 0.16 : 0.14), lineWidth: lineWidth)
            RingArc(progress: progress, tint: tint, lineWidth: lineWidth)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                if value != nil {
                    CountingText(value: progress * 100)
                        .font(Typography.ringValue(valueSize))
                        .foregroundStyle(theme.primaryText)
                    if let unit {
                        Text(unit)
                            .font(.system(size: valueSize * 0.42, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.secondaryText)
                    }
                } else {
                    Text("–")
                        .font(Typography.ringValue(valueSize))
                        .foregroundStyle(theme.tertiaryText)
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
        guard animated else { return }
        let target = Double(value ?? 0) / 100
        let wait = hasFilled ? 0 : delay
        // An empty ring on appear isn't a fill. Keep the stagger for the
        // first real score, which on launch lands a moment later.
        if value != nil { hasFilled = true }
        if reduceMotion {
            shown = target
        } else {
            withAnimation(Motion.fill.delay(wait)) { shown = target }
        }
    }
}

/// The filled part of a ring: a gradient that deepens towards the tip, and
/// a small glowing cap at the end.
struct RingArc: View, Animatable {
    var progress: Double
    let tint: Color
    let lineWidth: CGFloat

    // Nonisolated because Animatable isn't tied to the main actor.
    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let radius = size / 2
            let fraction = min(max(progress, 0), 1)
            let angle = Angle.degrees(-90 + 360 * fraction).radians
            ZStack {
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(
                        AngularGradient(
                            colors: [tint.opacity(0.5), tint],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360 * max(fraction, 0.02))
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                if fraction > 0.01 {
                    Circle()
                        .fill(tint)
                        .frame(width: lineWidth, height: lineWidth)
                        .shadow(color: tint.opacity(0.85), radius: lineWidth * 0.7)
                        .offset(x: radius * cos(angle), y: radius * sin(angle))
                }
            }
            .frame(width: size, height: size)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
    }
}

/// A whole number that counts towards its value when the value animates.
struct CountingText: View, Animatable {
    var value: Double
    var format: (Int) -> String = { $0.formatted() }

    nonisolated var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(Int(value.rounded())))
            .monospacedDigit()
    }
}

/// A ring with its label underneath, as used in the row on Today.
struct LabelledScoreRing: View {
    let kind: ScoreKind
    let value: Int?
    /// Short status under the label, e.g. "Learning" or "Optimal". Empty
    /// while the score is still loading; the line keeps its height.
    let caption: String
    /// Passed to the ring, so a row can fill in turn.
    var delay: Double = 0
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 100

    var body: some View {
        VStack(spacing: Space.xs) {
            ScoreRing(value: value, tint: kind.tint(theme), lineWidth: 9, valueSize: size * 0.27, delay: delay)
                .frame(width: size, height: size)
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    Image(systemName: kind.symbol)
                        .font(.system(.caption2, weight: .bold))
                        .foregroundStyle(kind.tint(theme))
                    Text(kind.title)
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                }
                Text(caption.isEmpty ? " " : caption)
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
                    .animation(reduceMotion ? nil : Motion.settle, value: caption)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue(caption.isEmpty ? "Loading" : value.map { "\($0) percent, \(caption)" } ?? caption)
        .accessibilityHint("Opens \(kind.title.lowercased()) details")
    }
}

/// A thin capsule progress bar, used where a ring would be too much.
struct ProgressCapsule: View {
    let fraction: Double
    let tint: Color
    var height: CGFloat = 6
    /// Fill from empty the first time the bar appears. Off by default:
    /// widgets draw a single frame and would show it empty.
    var fillsOnAppear = false
    /// Wait before that first fill, so a column of bars can fill in turn.
    var delay: Double = 0
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        let shown = fillsOnAppear && !appeared ? 0 : fraction
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(theme.colorScheme == .dark ? 0.16 : 0.14))
                Capsule()
                    .fill(LinearGradient(colors: [tint.opacity(0.7), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, proxy.size.width * min(max(shown, 0), 1)))
                    .opacity(shown > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? nil : Motion.settle, value: fraction)
        .onAppear {
            guard fillsOnAppear, !appeared else { return }
            withAnimation(Motion.resolve(Motion.fill.delay(delay), reduceMotion)) { appeared = true }
        }
        .accessibilityHidden(true)
    }
}
