import SwiftUI
import Charts

// The app's shared motion pieces, built on the springs in `Motion`. App
// target only: widgets render a single frame and the Watch has its own
// simpler motion, so nothing here is compiled for them.
//
// Every effect checks Reduce Motion. With it on, things fade instead of
// moving, and decorative effects (shine, pulses, wipes) are skipped.

// MARK: Rise

/// The default way new things arrive: they fade in while rising a few
/// points, and leave the same way in reverse.
struct RiseTransition: Transition {
    var distance: CGFloat = 14
    /// Also grow from this scale. Chat bubbles use it; cards don't, because
    /// scaling glass makes its edge shimmer.
    var scale: CGFloat = 1
    var anchor: UnitPoint = .center

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(RiseEffect(isIdentity: phase.isIdentity, distance: distance, scale: scale, anchor: anchor))
    }
}

extension Transition where Self == RiseTransition {
    /// Fade in while rising 14 points.
    static var rise: RiseTransition { RiseTransition() }
}

private struct RiseEffect: ViewModifier {
    let isIdentity: Bool
    let distance: CGFloat
    let scale: CGFloat
    let anchor: UnitPoint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let moving = !isIdentity && !reduceMotion
        content
            .opacity(isIdentity ? 1 : 0)
            .scaleEffect(moving ? scale : 1, anchor: anchor)
            .offset(y: moving ? distance : 0)
    }
}

// MARK: Entrance

enum EntranceStyle {
    /// Fades in while rising. Cards and sections.
    case rise
    /// Grows from small with a little bounce. Medals and tiles.
    case pop
}

extension View {
    /// Plays once, the first time the view appears: it rises (or pops) into
    /// place after a delay set by `index`, so a screen's sections arrive top
    /// to bottom. Coming back to the screen doesn't replay it.
    func entrance(_ index: Int = 0, style: EntranceStyle = .rise) -> some View {
        modifier(Entrance(delay: Motion.stagger(index, step: style == .rise ? 0.05 : 0.04), style: style))
    }
}

private struct Entrance: ViewModifier {
    let delay: Double
    let style: EntranceStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let moving = !shown && !reduceMotion
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(moving && style == .pop ? 0.55 : 1)
            .offset(y: moving && style == .rise ? 18 : 0)
            .onAppear {
                guard !shown else { return }
                if reduceMotion {
                    withAnimation(.easeOut(duration: 0.2)) { shown = true }
                } else {
                    withAnimation((style == .rise ? Motion.rise : Motion.pop).delay(delay)) { shown = true }
                }
            }
    }
}

// MARK: Drawing on

extension View {
    /// The view is uncovered from the leading edge the first time it
    /// appears, as if drawn left to right. For timelines and lines.
    func drawsOn(delay: Double = 0.15, duration: Double = 0.9) -> some View {
        modifier(DrawOn(delay: delay, duration: duration, plotOnly: false))
    }

    /// The same for a chart, but only its plotted marks: the axes and
    /// labels are there from the start and the data draws across them.
    func plotDrawsOn(delay: Double = 0.15, duration: Double = 0.9) -> some View {
        modifier(DrawOn(delay: delay, duration: duration, plotOnly: true))
    }
}

private struct DrawOn: ViewModifier {
    let delay: Double
    let duration: Double
    let plotOnly: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0

    func body(content: Content) -> some View {
        let shown = reduceMotion ? 1 : progress
        Group {
            if plotOnly {
                content.chartPlotStyle { plot in
                    plot.mask { WipeMask(progress: shown) }
                }
            } else {
                content.mask { WipeMask(progress: shown) }
            }
        }
        .onAppear {
            guard progress < 1 else { return }
            withAnimation(Motion.resolve(.easeInOut(duration: duration).delay(delay), reduceMotion)) { progress = 1 }
        }
    }
}

/// Uncovers its view from the leading edge behind a soft front of fixed
/// width. The mask reaches 60 points past every edge, so labels hanging
/// outside the view aren't cut off, and when fully open the soft front
/// sits past the trailing edge where it can't dim anything.
private struct WipeMask: View {
    var progress: CGFloat
    private let bleed: CGFloat = 60
    private let feather: CGFloat = 44

    var body: some View {
        GeometryReader { proxy in
            let span = proxy.size.width + bleed * 2 + feather
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 1 - feather / span),
                    .init(color: .black.opacity(0), location: 1),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: span, height: proxy.size.height + bleed * 2)
            .offset(x: -bleed - span * (1 - progress), y: -bleed)
        }
    }
}

// MARK: Goal reached

/// Two rings that spread out from a shape and fade, for the moment a goal
/// is reached. Add one to `count` to play it.
struct CompletionPulse<S: InsettableShape>: View {
    let count: Int
    let tint: Color
    let shape: S
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        PulseRings(progress: Double(count), count: count, tint: tint, shape: shape)
            .animation(reduceMotion ? nil : .easeOut(duration: 1.4), value: count)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// `progress` runs from `count - 1` to `count` while the pulse plays, so
/// the rings only show during that stretch and the view needs no reset.
private struct PulseRings<S: InsettableShape>: View, Animatable {
    var progress: Double
    let count: Int
    let tint: Color
    let shape: S

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let local = min(max(progress - Double(count - 1), 0), 1)
        ZStack {
            ForEach(0..<2, id: \.self) { index in
                // The second ring trails the first.
                let t = min(max((local - Double(index) * 0.2) / 0.8, 0), 1)
                shape
                    .strokeBorder(tint, lineWidth: 1 + 3 * (1 - t))
                    .scaleEffect(1 + 0.28 * t)
                    .opacity(t > 0 && t < 1 ? 0.85 * (1 - t) : 0)
            }
        }
    }
}

// MARK: Shine

extension View {
    /// A soft band of light crosses the view once, a moment after it first
    /// appears. Used on earned medals. Skipped with Reduce Motion.
    func shine<S: Shape>(in shape: S, delay: Double = 0.4) -> some View {
        modifier(Shine(shape: shape, delay: delay))
    }
}

private struct Shine<S: Shape>: ViewModifier {
    let shape: S
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swept = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if !reduceMotion {
                    GeometryReader { proxy in
                        let width = proxy.size.width
                        LinearGradient(
                            colors: [.white.opacity(0), .white.opacity(0.5), .white.opacity(0)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: width * 0.42, height: proxy.size.height * 1.8)
                        .rotationEffect(.degrees(20))
                        .offset(x: swept ? width * 1.25 : -width * 0.75, y: -proxy.size.height * 0.4)
                    }
                    .clipShape(shape)
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .onAppear {
                guard !swept, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).delay(delay)) { swept = true }
            }
    }
}

// MARK: Zoom

extension View {
    /// Marks this view as the place a zoom transition starts from and
    /// shrinks back into. Does nothing without a namespace, so a card can
    /// be used both on Today (which zooms) and elsewhere (which doesn't).
    @ViewBuilder
    func zoomSource(_ id: some Hashable, in namespace: Namespace.ID?, cornerRadius: CGFloat = Radius.card) -> some View {
        if let namespace {
            matchedTransitionSource(id: id, in: namespace) { source in
                source.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            self
        }
    }
}
