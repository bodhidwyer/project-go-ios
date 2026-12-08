import SwiftUI

/// A plain capsule progress bar. `segments` is kept for older call sites
/// and ignored: the segmented look read as busy next to the score rings.
struct TrackBar: View {
    var fraction: Double
    var tint: Color
    var track: Color
    var segments = 24
    var height: CGFloat = 8
    /// Fill from empty the first time the bar appears. Off by default for
    /// widgets, which draw a single frame.
    var fillsOnAppear = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        let shown = fillsOnAppear && !appeared ? 0 : fraction
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(tint)
                    .frame(width: max(height, proxy.size.width * min(max(shown, 0), 1)))
                    .opacity(shown > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .animation(Motion.resolve(Motion.settle, reduceMotion), value: fraction)
        .onAppear {
            guard fillsOnAppear, !appeared else { return }
            withAnimation(Motion.resolve(Motion.fill.delay(0.25), reduceMotion)) { appeared = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((min(1, fraction) * 100).rounded(.down))) percent")
    }
}
