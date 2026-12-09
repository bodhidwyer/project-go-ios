import SwiftUI

/// Liquid Glass with a fallback. On iOS 26 surfaces use the system glass
/// material, which bends and tints what's behind it; on iOS 17 and 18 the
/// same call draws a solid themed fill so layouts don't change.
extension View {
    func glassSurface<S: Shape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: Color
    ) -> some View {
        modifier(GlassSurface(shape: shape, tint: tint, interactive: interactive, fallback: fallback))
    }
}

private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?
    let interactive: Bool
    let fallback: Color

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(glass, in: shape)
        } else {
            content.background(fallback, in: shape)
        }
    }

    @available(iOS 26, *)
    private var glass: Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}

/// Groups nearby glass shapes so they blend and morph together on iOS 26.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = Space.s
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

/// The page backdrop: the theme's canvas with soft pools of the score
/// colours near the top. Glass needs something behind it to bend; on a flat
/// black or grey page it just looks grey.
struct AmbientBackdrop: View {
    var tints: [Color]
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            theme.canvas
            if !reduceTransparency {
                GeometryReader { proxy in
                    let w = proxy.size.width
                    ZStack {
                        ForEach(Array(tints.prefix(3).enumerated()), id: \.offset) { index, tint in
                            pool(tint, index: index, width: w)
                        }
                    }
                    .frame(width: w, height: w * 1.4, alignment: .top)
                    .blur(radius: 70)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// One soft colour pool. Split out so the type checker stays fast.
    private func pool(_ tint: Color, index: Int, width w: CGFloat) -> some View {
        let opacity: Double = theme.colorScheme == .dark ? 0.32 : 0.22
        let xs: [CGFloat] = [-w * 0.32, w * 0.34, 0]
        let ys: [CGFloat] = [-w * 0.15, w * 0.05, w * 0.55]
        return Circle()
            .fill(tint.opacity(opacity))
            .frame(width: w * 0.9, height: w * 0.9)
            .offset(x: xs[index], y: ys[index])
    }
}
