import SwiftUI

/// A short burst of small stars and sparkles from the middle of a view,
/// played each time `trigger` goes up: a goal reached, a plan finished.
/// It sits in an overlay, takes no taps and is hidden from VoiceOver. With
/// Reduce Motion it doesn't play; pair it with `CompletionPulse` or a
/// haptic so the moment still registers.
struct CelebrationBurst: View {
    let trigger: Int
    let tint: Color
    var count = 18
    var reach: ClosedRange<CGFloat> = 56...120

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst: Burst?

    struct Burst: Identifiable {
        let id = UUID()
        let particles: [Particle]
    }

    struct Particle: Identifiable {
        let id: Int
        let angle: Double
        let distance: CGFloat
        let size: CGFloat
        let symbol: String
        let spin: Double
    }

    private static let symbols = ["star.fill", "sparkle", "circle.fill", "diamond.fill"]

    var body: some View {
        ZStack {
            if let burst {
                ForEach(burst.particles) { particle in
                    BurstParticle(particle: particle, tint: tint)
                }
                .id(burst.id)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { old, new in
            guard new > old, !reduceMotion else { return }
            fire()
        }
    }

    private func fire() {
        let step = 2 * Double.pi / Double(count)
        let particles = (0..<count).map { index in
            Particle(
                id: index,
                angle: Double(index) * step + .random(in: -0.25...0.25),
                distance: .random(in: reach),
                size: .random(in: 7...13),
                symbol: Self.symbols[index % Self.symbols.count],
                spin: .random(in: -200...200)
            )
        }
        let fresh = Burst(particles: particles)
        burst = fresh
        Task {
            try? await Task.sleep(for: .seconds(1.3))
            if burst?.id == fresh.id { burst = nil }
        }
    }
}

private struct BurstParticle: View {
    let particle: CelebrationBurst.Particle
    let tint: Color
    @State private var flown = false
    @State private var faded = false

    var body: some View {
        Image(systemName: particle.symbol)
            .font(.system(size: particle.size, weight: .bold))
            .foregroundStyle(tint)
            .scaleEffect(flown ? 1 : 0.2)
            .rotationEffect(.degrees(flown ? particle.spin : 0))
            .offset(
                x: flown ? cos(particle.angle) * particle.distance : 0,
                y: flown ? sin(particle.angle) * particle.distance : 0
            )
            .opacity(faded ? 0 : 1)
            .onAppear {
                withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) { flown = true }
                withAnimation(.easeIn(duration: 0.4).delay(0.6)) { faded = true }
            }
    }
}
