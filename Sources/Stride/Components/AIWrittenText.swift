import SwiftUI

/// Text that Apple Intelligence writes on this iPhone, streamed in as it's
/// written. While it waits, three soft lines shimmer in its place. When the
/// model isn't available it shows `fallback` (or nothing, if there is none),
/// so callers can put it anywhere without a second code path.
///
/// What it wrote is kept for the session, keyed by task and prompt, so
/// scrolling back to a card doesn't write it again. A new prompt (new
/// numbers) writes a new one.
struct AIWrittenText: View {
    let task: String
    let prompt: String
    var fallback: String? = nil
    var showsFootnote = true

    @Environment(\.theme) private var theme
    @State private var text = ""
    @State private var phase: Phase = .idle
    @State private var usedModel = false

    private enum Phase { case idle, writing, done }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if phase == .writing && text.isEmpty {
                WritingShimmer()
                    .transition(.opacity)
            }
            if !text.isEmpty {
                Text(text)
                    .font(Typography.body)
                    .foregroundStyle(theme.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .transition(.opacity)
            }
            if showsFootnote, phase == .done, usedModel {
                Label("Written on this iPhone by Apple Intelligence", systemImage: "apple.intelligence")
                    .font(Typography.caption)
                    .foregroundStyle(theme.tertiaryText)
            }
        }
        .animation(.easeOut(duration: 0.25), value: phase)
        .task(id: Self.key(task, prompt)) { await write() }
    }

    private func write() async {
        let key = Self.key(task, prompt)
        if let cached = AITextCache.texts[key] {
            text = cached
            usedModel = true
            phase = .done
            return
        }
        text = ""
        phase = .writing
        if let written = await OnDeviceAI.write(task: task, prompt: prompt, onUpdate: { text = $0 }) {
            AITextCache.texts[key] = written
            text = written
            usedModel = true
        } else {
            text = fallback ?? ""
            usedModel = false
        }
        phase = .done
    }

    private static func key(_ task: String, _ prompt: String) -> String { task + "\u{1F}" + prompt }
}

/// What the model wrote this session.
@MainActor
enum AITextCache {
    static var texts: [String: String] = [:]

    /// Forget everything, for example after new data arrives.
    static func clear() { texts.removeAll() }
}

/// Three placeholder lines with a highlight that sweeps across while the
/// model writes. Still with Reduce Motion.
struct WritingShimmer: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let phase = reduceMotion ? 0.5 : (context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6)
            VStack(alignment: .leading, spacing: Space.xs) {
                ForEach([1.0, 0.92, 0.6], id: \.self) { width in
                    GeometryReader { proxy in
                        Capsule()
                            .fill(theme.secondaryText.opacity(0.16))
                            .overlay {
                                LinearGradient(
                                    colors: [.clear, theme.primaryText.opacity(0.18), .clear],
                                    startPoint: .leading, endPoint: .trailing
                                )
                                .frame(width: proxy.size.width * 0.4)
                                .offset(x: (phase * 1.8 - 0.6) * proxy.size.width)
                            }
                            .clipShape(Capsule())
                            .frame(width: proxy.size.width * width)
                    }
                    .frame(height: 12)
                }
            }
        }
        .accessibilityLabel("Writing")
    }
}
