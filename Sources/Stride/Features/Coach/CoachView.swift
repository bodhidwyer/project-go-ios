import SwiftUI
import ProjectGoKit

/// Chat with a free on-device coach. Apple Intelligence is optional: a set of
/// local, topic-aware coaching tips keeps the screen useful on every phone.
struct CoachView: View {
    @Environment(CoachStore.self) private var coach
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    @State private var draft = ""
    @State private var showingSettings = false
    @State private var introHasAppeared = false
    @FocusState private var inputFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let suggestions = [
        "How hard should I train today?",
        "Why is my recovery where it is?",
        "How can I sleep better tonight?",
        "Plan a walk to finish my steps",
    ]

    var body: some View {
        NavigationStack {
            conversation
            .background { AmbientBackdrop(tints: [theme.recovery, theme.sleep, theme.hydration]) }
            .navigationTitle("Coach")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("New conversation", systemImage: "square.and.pencil") { coach.clear() }
                        Button("Coach settings", systemImage: "slider.horizontal.3") { showingSettings = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Coach options")
                }
            }
            .sheet(isPresented: $showingSettings) {
                CoachSettingsSheet()
                    .environment(\.theme, theme)
            }
            .task {
                await services.purchases.load()
                coach.setHistoryEnabled(preferences.snapshot.coachHistoryEnabled && services.plus.isUnlocked)
            }
            .onChange(of: preferences.snapshot.coachHistoryEnabled) { _, enabled in
                coach.setHistoryEnabled(enabled && services.plus.isUnlocked)
            }
        }
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.s) {
                    if coach.turns.isEmpty {
                        intro
                    }
                    // New messages rise in from their own side; the typing dots
                    // grow out of the coach's corner.
                    ForEach(coach.turns) { turn in
                        Bubble(turn: turn)
                            .id(turn.id)
                            .transition(RiseTransition(distance: 16, scale: 0.92, anchor: turn.role == .user ? .bottomTrailing : .bottomLeading))
                    }
                    if coach.isThinking {
                        TypingIndicator()
                            .id("typing")
                            .transition(RiseTransition(distance: 8, scale: 0.6, anchor: .bottomLeading))
                    }
                    if let error = coach.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(Typography.caption)
                            .foregroundStyle(theme.warning)
                            .padding(.horizontal, Space.xs)
                    }
                }
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.s)
                .animation(Motion.resolve(Motion.rise, reduceMotion), value: coach.turns.count)
                .animation(Motion.resolve(Motion.pop, reduceMotion), value: coach.isThinking)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: coach.turns.count) { _, _ in
                if let id = coach.turns.last?.id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } }
            }
            .onChange(of: coach.isThinking) { _, thinking in
                if thinking { withAnimation { proxy.scrollTo("typing", anchor: .bottom) } }
            }
            // Keep the newest words in view while a reply streams in.
            .onChange(of: coach.turns.last?.text) { _, _ in
                guard coach.isSending, let id = coach.turns.last?.id else { return }
                proxy.scrollTo(id, anchor: .bottom)
            }
            .safeAreaInset(edge: .bottom) { inputBar }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Card {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Image(systemName: "sparkles")
                        .font(.system(.title2))
                        .foregroundStyle(theme.recovery)
                        .rotationEffect(.degrees(reduceMotion || introHasAppeared ? 0 : -24))
                        .scaleEffect(reduceMotion || introHasAppeared ? 1 : 0.72)
                        .animation(Motion.resolve(Motion.pop, reduceMotion), value: introHasAppeared)
                        .onAppear { introHasAppeared = true }
                        .accessibilityHidden(true)
                    Text("Ask about your day")
                        .font(Typography.sectionTitle)
                        .foregroundStyle(theme.primaryText)
                    Text(preferences.snapshot.coachSharesHealthSummary
                         ? "The on-device coach can use today's scores, steps and water to make replies more personal."
                         : "The coach uses general tips. Turn on today's numbers in coach settings for replies that fit your day.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                    Label(coach.engineDescription, systemImage: "iphone")
                        .font(Typography.caption)
                        .foregroundStyle(theme.tertiaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        Task { await coach.send(suggestion, healthSummary: summary) }
                    } label: {
                        HStack {
                            Text(suggestion)
                                .font(Typography.label)
                                .foregroundStyle(theme.primaryText)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(.caption, weight: .semibold))
                                .foregroundStyle(theme.tertiaryText)
                        }
                        .padding(.horizontal, Space.m)
                        .frame(minHeight: 48)
                        .glassSurface(in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous), interactive: true, fallback: theme.card)
                    }
                    .buttonStyle(CardButtonStyle())
                }
            }
        }
        .padding(.bottom, Space.s)
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: Space.xs) {
            TextField("Message your coach", text: $draft, axis: .vertical)
                .lineLimit(1...5)
                .focused($inputFocused)
                .padding(.horizontal, Space.m)
                .padding(.vertical, 11)
                .foregroundStyle(theme.primaryText)
                .glassSurface(in: RoundedRectangle(cornerRadius: 22, style: .continuous), interactive: true, fallback: theme.card)
            Button {
                let text = draft
                draft = ""
                Task { await coach.send(text, healthSummary: summary) }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(.body, weight: .bold))
                    .foregroundStyle(canSend ? Color.black : theme.secondaryText)
                    .frame(width: 44, height: 44)
                    .glassSurface(in: Circle(), tint: theme.recovery.opacity(canSend ? 0.9 : 0.25), interactive: true, fallback: theme.buttonFill.opacity(canSend ? 1 : 0.3))
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.xs)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !coach.isSending
    }

    /// Today's numbers in plain lines. Built only when sharing is on.
    private var summary: String? {
        guard preferences.snapshot.coachSharesHealthSummary else { return nil }
        return HealthSummary.today(preferences: preferences, activity: activity, hydration: hydration, scores: scores)
    }
}

private struct Bubble: View {
    let turn: CoachStore.Turn
    @Environment(\.theme) private var theme

    var body: some View {
        let mine = turn.role == .user
        HStack {
            if mine { Spacer(minLength: 48) }
            Text(LocalizedStringKey(turn.text))
                .font(Typography.body)
                .foregroundStyle(theme.primaryText)
                .textSelection(.enabled)
                .padding(.horizontal, Space.m)
                .padding(.vertical, Space.s)
                .glassSurface(in: RoundedRectangle(cornerRadius: 20, style: .continuous), tint: mine ? theme.recovery.opacity(0.55) : nil, fallback: mine ? theme.buttonFill : theme.card)
            if !mine { Spacer(minLength: 32) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(mine ? "You said" : "Coach said")
        .accessibilityValue(turn.text)
    }
}

/// Three dots that hop in a wave while the coach writes. Still with
/// Reduce Motion.
private struct TypingIndicator: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    let lift = reduceMotion ? 0 : Self.hop(time: time, index: index)
                    Circle()
                        .fill(theme.secondaryText.opacity(0.35 + 0.65 * lift))
                        .frame(width: 7, height: 7)
                        .offset(y: -4 * lift)
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, 14)
            .glassSurface(in: Capsule(), fallback: theme.card)
        }
        .accessibilityLabel("Coach is typing")
    }

    /// 0 at rest, 1 at the top of the hop. Each dot hops a beat after the
    /// one before, then all three rest for a moment.
    private static func hop(time: TimeInterval, index: Int) -> Double {
        let cycle = 1.3
        let position = (time / cycle - Double(index) * 0.12).truncatingRemainder(dividingBy: 1)
        let wrapped = position < 0 ? position + 1 : position
        guard wrapped < 0.36 else { return 0 }
        return sin(wrapped / 0.36 * .pi)
    }
}

private struct CoachSettingsSheet: View {
    @Environment(Preferences.self) private var preferences
    @Environment(FeatureServices.self) private var services
    @Environment(CoachStore.self) private var coach
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Use today's numbers", isOn: Binding(
                        get: { preferences.snapshot.coachSharesHealthSummary },
                        set: { value in preferences.update { $0.coachSharesHealthSummary = value } }
                    ))
                } footer: {
                    Text("When on, today's scores, steps, water, HRV and resting heart rate are included in the prompt sent only to Apple's on-device model. Nothing is sent to Stride or another AI service.")
                }
                Section {
                    if services.plus.isUnlocked {
                        Toggle("Save conversations on this iPhone", isOn: Binding(
                            get: { preferences.snapshot.coachHistoryEnabled },
                            set: { enabled in
                                preferences.update { $0.coachHistoryEnabled = enabled }
                                coach.setHistoryEnabled(enabled)
                            }
                        ))
                    } else {
                        NavigationLink {
                            StoreView(feature: .coachLibrary)
                        } label: {
                            Label("Save up to 80 messages · Plus", systemImage: "lock.fill")
                        }
                    }
                } header: {
                    Text("Conversation library")
                } footer: {
                    Text("History is off until you turn it on. Up to 80 messages stay on this device and are removed when you switch the library off.")
                }
            }
            .navigationTitle("Coach settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
