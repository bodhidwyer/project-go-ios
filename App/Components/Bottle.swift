import SwiftUI

/// The water bottle on the Water screen.
///
/// The level is real data (today's total over the goal). The surface ripples
/// gently with a time-driven sine wave; with Reduce Motion on it's a flat,
/// still line. Drawn entirely in code so it scales and themes cleanly.
struct Bottle: View {
    var fraction: Double
    var tint: Color
    var glass: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownFraction: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            ZStack {
                BottleShape()
                    .fill(glass.opacity(0.14))
                WaterSurface(level: shownFraction, phase: phase, amplitude: reduceMotion ? 0 : 5)
                    .fill(tint.gradient)
                    .clipShape(BottleShape())
                BottleShape()
                    .stroke(glass.opacity(0.45), lineWidth: 1.5)
                Cap()
                    .fill(glass.opacity(0.9))
            }
        }
        .aspectRatio(0.42, contentMode: .fit)
        .onAppear { shownFraction = fraction }
        .onChange(of: fraction) { _, newValue in
            withAnimation(Motion.resolve(Motion.settle, reduceMotion)) { shownFraction = newValue }
        }
        .accessibilityHidden(true)
    }
}

/// Body of the bottle: straight sides, rounded shoulders and base.
struct BottleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let neckWidth = rect.width * 0.46
        let neckTop = rect.minY + rect.height * 0.08
        let shoulder = rect.minY + rect.height * 0.2
        let corner = rect.width * 0.22
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - neckWidth / 2, y: neckTop))
        path.addLine(to: CGPoint(x: rect.midX + neckWidth / 2, y: neckTop))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: shoulder + corner),
            control1: CGPoint(x: rect.midX + neckWidth / 2, y: shoulder),
            control2: CGPoint(x: rect.maxX, y: shoulder)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - corner))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - corner, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + corner, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - corner), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: shoulder + corner))
        path.addCurve(
            to: CGPoint(x: rect.midX - neckWidth / 2, y: neckTop),
            control1: CGPoint(x: rect.minX, y: shoulder),
            control2: CGPoint(x: rect.midX - neckWidth / 2, y: shoulder)
        )
        path.closeSubpath()
        return path
    }
}

private struct Cap: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width * 0.52
        let height = rect.height * 0.075
        return Path(roundedRect: CGRect(x: rect.midX - width / 2, y: rect.minY, width: width, height: height), cornerRadius: height * 0.3)
    }
}

private struct WaterSurface: Shape {
    var level: Double
    var phase: Double
    var amplitude: CGFloat

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // The usable volume sits between the shoulder and the base.
        let top = rect.minY + rect.height * 0.2
        let fillHeight = (rect.maxY - top) * CGFloat(min(1, max(0, level)))
        let surface = rect.maxY - fillHeight
        var path = Path()
        guard level > 0 else { return path }
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        let wavelength = rect.width * 1.1
        stride(from: rect.minX, through: rect.maxX, by: 2).forEach { x in
            let y = surface + sin((x / wavelength + CGFloat(phase) * 0.35) * 2 * .pi) * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
