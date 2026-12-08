import SwiftUI

/// A plain capsule progress bar. `segments` is kept for older call sites
/// and ignored: the segmented look read as busy next to the score rings.
struct TrackBar: View {
    var fraction: Double
    var tint: Color
    var track: Color
    var segments = 24
    var height: CGFloat = 8

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(tint)
                    .frame(width: max(height, proxy.size.width * min(max(fraction, 0), 1)))
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .animation(Motion.resolve(Motion.settle, reduceMotion), value: fraction)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((min(1, fraction) * 100).rounded(.down))) percent")
    }
}
