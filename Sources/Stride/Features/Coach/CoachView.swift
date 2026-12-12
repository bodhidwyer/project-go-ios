import SwiftUI
import ProjectGoKit

/// Chat with the AI coach. It runs on the person's own Claude API key,
/// stored in the Keychain, and sees health numbers only if they allow it.
struct CoachView: View {
    @Environment(CoachStore.self) private var coach
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    @State private var draft = ""
    @State private var showingSettings = false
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
            Group {
                if coach.hasKey {
                    conversation
                } else {
                    CoachSetup()
                }
            }
            .background { AmbientBackdrop(tints: [theme.recovery, theme.sleep, theme.hydration]) }
            .navigationTitle("Coach")
            .toolbar {
                if coach.hasKey {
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
            }
            .sheet(isPresented: $showingSettings) {
                CoachSettingsSheet()
                    .environment(\.theme, theme)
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
                    if coach.isSending {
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
                .animation(Motion.resolve(Motion.pop, reduceMotion), value: coach.isSending)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: coach.turns.count) { _, _ in
                if let id = coach.turns.last?.id { withAnimation { proxy.scrollTo(id, anchor: .bottom) } }
            }
            .onChange(of: coach.isSending) { _, sending in
                if sending { withAnimation { proxy.scrollTo("typing", anchor: .bottom) } }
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
                        .accessibilityHidden(true)
                    Text("Ask about your day")
                        .font(Typography.sectionTitle)
                        .foregroundStyle(theme.primaryText)
                    Text(preferences.snapshot.coachSharesHealthSummary
                         ? "The coach can see today's scores, steps and water, so answers fit how you're doing."
                         : "The coach can't see your health numbers. Turn on sharing in coach settings for answers that fit your day.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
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
        let today = scores.todayScores
        var lines: [String] = []
        lines.append("Date: \(Date.now.formatted(date: .complete, time: .shortened))")
        if let steps = activity.todaySteps { lines.append("Steps so far: \(Int(steps)) of a \(preferences.stepGoal()) goal") }
        let water = hydration.total(on: DayKey(.now))
        lines.append("Water so far: \(Int(water)) ml of a \(Int(preferences.waterGoal())) ml goal")
        if let sleep = today.sleep, let night = today.night {
            lines.append("Sleep score: \(sleep.value)/100, asleep \(ScoreCopy.duration(night.asleep)) (need \(ScoreCopy.duration(sleep.need)))")
            if night.hasStages {
                lines.append("Deep \(ScoreCopy.duration(night.duration(of: .deep))), REM \(ScoreCopy.duration(night.duration(of: .rem))), awake \(ScoreCopy.duration(night.awake))")
            }
        } else {
            lines.append("Sleep: no data for last night")
        }
        switch scores.recoveryState {
        case .ready(let score): lines.append("Recovery: \(score.value)/99, target strain \(DailyBrief.targetStrain(recovery: score.value).lowerBound) to \(DailyBrief.targetStrain(recovery: score.value).upperBound)")
        case .learning(let days): lines.append("Recovery: still learning the baseline (\(days) of \(RecoveryScore.minimumBaselineDays) days)")
        case .noData: lines.append("Recovery: no heart data")
        }
        if let hrv = today.hrv { lines.append("HRV: \(Int(hrv)) ms" + (scores.hrvBaseline.map { ", usual \(Int($0)) ms" } ?? "")) }
        if let rhr = today.restingHeartRate { lines.append("Resting heart rate: \(Int(rhr)) bpm" + (scores.restingBaseline.map { ", usual \(Int($0)) bpm" } ?? "")) }
        if let strain = today.strain {
            lines.append("Strain so far: \(strain.value)/100; zone minutes 1-5: \(strain.zoneMinutes.map { String(Int($0)) }.joined(separator: ", "))")
        }
        return lines.joined(separator: "\n")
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

/// First run: explain what the coach needs and take the key.
private struct CoachSetup: View {
    @Environment(CoachStore.self) private var coach
    @Environment(Preferences.self) private var preferences
    @Environment(\.theme) private var theme
    @State private var key = ""
    @State private var invalid = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Card(padding: Space.l) {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Image(systemName: "sparkles")
                            .font(.system(.largeTitle))
                            .foregroundStyle(theme.recovery)
                            .accessibilityHidden(true)
                        Text("Your own AI coach")
                            .font(Typography.sectionTitle)
                            .foregroundStyle(theme.primaryText)
                        Text("The coach uses Claude, made by Anthropic. It runs on your own API key, so you pay Anthropic directly for what you use, usually a cent or two per question. The key stays in this iPhone's Keychain.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        Link(destination: URL(string: "https://console.anthropic.com/settings/keys")!) {
                            Label("Get a key from the Claude Console", systemImage: "arrow.up.right.square")
                                .font(.app(.subheadline, weight: .semibold))
                        }
                        .tint(theme.recovery)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        SecureField("Paste your API key", text: $key)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(.body, design: .monospaced))
                            .padding(Space.s)
                            .background(theme.cardRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        if invalid {
                            Text("That doesn't look like an API key.")
                                .font(Typography.caption)
                                .foregroundStyle(theme.warning)
                        }
                        Toggle(isOn: Binding(
                            get: { preferences.snapshot.coachSharesHealthSummary },
                            set: { value in preferences.update { $0.coachSharesHealthSummary = value } }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Share today's numbers")
                                    .font(Typography.label)
                                    .foregroundStyle(theme.primaryText)
                                Text("Sends a short summary of today's scores, steps and water with each question.")
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.secondaryText)
                            }
                        }
                        .tint(theme.recovery)
                        Button("Save key") {
                            invalid = !coach.saveKey(key)
                            if !invalid { key = "" }
                        }
                        .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
                        .disabled(key.isEmpty)
                    }
                }
                Text("Your questions, and the summary if you share it, go to Anthropic to get an answer. Nothing else leaves your device. The coach isn't a doctor.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.tertiaryText)
                    .padding(.horizontal, Space.xs)
            }
            .padding(Space.m)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

private struct CoachSettingsSheet: View {
    @Environment(CoachStore.self) private var coach
    @Environment(Preferences.self) private var preferences
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Share today's numbers", isOn: Binding(
                        get: { preferences.snapshot.coachSharesHealthSummary },
                        set: { value in preferences.update { $0.coachSharesHealthSummary = value } }
                    ))
                } footer: {
                    Text("When on, each question includes today's scores, steps, water, HRV and resting heart rate.")
                }
                Section {
                    Button("Remove API key", role: .destructive) {
                        coach.removeKey()
                        dismiss()
                    }
                } footer: {
                    Text("Deletes the key from this iPhone and clears the conversation.")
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
