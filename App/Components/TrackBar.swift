import SwiftUI

/// Progress drawn as a row of short segments rather than a ring. Reads like a
/// running track or a ruler, and stays legible at widget sizes.
struct TrackBar: View {
    var fraction: Double
    var tint: Color
    var track: Color
    var segments = 24
    var height: CGFloat = 10

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let gap: CGFloat = 3
            let width = (proxy.size.width - gap * CGFloat(segments - 1)) / CGFloat(segments)
            let filled = fraction * Double(segments)
            HStack(spacing: gap) {
                ForEach(0..<segments, id: \.self) { index in
                    let amount = min(1, max(0, filled - Double(index)))
                    ZStack(alignment: .leading) {
                        Capsule().fill(track)
                        Capsule().fill(tint).frame(width: width * amount)
                    }
                    .frame(width: width)
                }
            }
        }
        .frame(height: height)
        .animation(Motion.resolve(Motion.settle, reduceMotion), value: fraction)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((min(1, fraction) * 100).rounded(.down))) percent")
    }
}
