import SwiftUI
import ProjectGoKit

struct WeeklyHabitExperimentView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(CoachStore.self) private var coach
    @Environment(\.theme) private var theme
    @State private var generating = false

    private var isPlus: Bool { services.plus.isUnlocked }
    private var week: ClosedRange<DayKey> { Period.containing(activity.today, kind: .week).days }
    private var completedSteps: [Double] {
        week.days().filter { $0 < activity.today }.compactMap { activity.dailySteps[$0] }
    }
    private var experiment: String? { preferences.snapshot.habitExperimentText }
    private var daysInExperiment: Int? {
        guard let start = preferences.snapshot.habitExperimentStartedOn else { return nil }
        return max(1, min(7, start.days(until: activity.today) + 1))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Label("One small change for this week", systemImage: "sparkles")
                            .font(Typography.sectionTitle)
                        Text("Coach looks for one manageable habit experiment based on your recent movement, water and available recovery scores. Keep it gentle and treat the result as personal exploration, not medical advice.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                        if isPlus {
                            Toggle("Include my weekly health summary", isOn: Binding(
                                get: { preferences.snapshot.coachSharesHealthSummary },
                                set: { value in preferences.update { $0.coachSharesHealthSummary = value } }
                            ))
                            Button {
                                Task { await generate() }
                            } label: {
                                HStack {
                                    if generating { ProgressView().tint(theme.onButton) }
                                    Text(generating ? "Thinking on device…" : "Create this week's experiment")
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
                            .disabled(generating || !preferences.snapshot.coachSharesHealthSummary)
                        } else {
                            NavigationLink {
                                StoreView(feature: .habitExperiment)
                            } label: {
                                Label("Unlock habit experiments · Plus", systemImage: "lock.fill")
                            }
                        }
                    }
                }

                if isPlus, let experiment {
                    Card {
                        VStack(alignment: .leading, spacing: Space.s) {
                            Text("Your experiment").font(Typography.sectionTitle)
                            Text(experiment).font(Typography.label).foregroundStyle(theme.primaryText)
                            if let daysInExperiment {
                                Label("Day \(daysInExperiment) of 7", systemImage: daysInExperiment == 7 ? "checkmark.circle.fill" : "calendar")
                                    .font(Typography.label.weight(.semibold))
                                    .foregroundStyle(theme.recovery)
                                ProgressView(value: Double(daysInExperiment), total: 7).tint(theme.recovery)
                            } else {
                                Button("I’ll try this for a week", systemImage: "play.circle.fill") {
                                    preferences.update { $0.habitExperimentStartedOn = activity.today }
                                    Haptics.commit()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                }

                if isPlus {
                    Card {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text("Signals Coach can use").font(Typography.sectionTitle)
                            source("Movement", completedSteps.isEmpty ? "No completed step days this week" : "\(completedSteps.count) completed days · \(Int(completedSteps.reduce(0, +) / Double(completedSteps.count)).formatted()) average steps")
                            let waterDays = week.days().filter { $0 < activity.today }.map { hydration.total(on: $0) }.filter { $0 > 0 }
                            source("Water", waterDays.isEmpty ? "No water logged this week" : "\(waterDays.count) logged days")
                            let recovery = week.days().compactMap { scores.days[$0]?.recovery?.value }
                            source("Recovery", recovery.isEmpty ? "No recovery scores available" : "\(recovery.count) available scores")
                            Text("No data is sent to a server. Apple’s on-device model is used when available; otherwise Coach gives a local suggestion.")
                                .font(Typography.caption)
                                .foregroundStyle(theme.tertiaryText)
                        }
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m)
        }
        .background { AmbientBackdrop(tints: [theme.recovery, theme.activity, theme.sleep]) }
        .navigationTitle("Habit experiment")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
    }

    private func source(_ title: String, _ detail: String) -> some View {
        LabeledContent(title, value: detail).font(Typography.caption)
    }

    private func generate() async {
        guard preferences.snapshot.coachSharesHealthSummary else { return }
        generating = true
        defer { generating = false }
        let waterDays = week.days().filter { $0 < activity.today }.map { hydration.total(on: $0) }.filter { $0 > 0 }
        let recovery = week.days().compactMap { scores.days[$0]?.recovery?.value }
        let summary = """
        Week starting \(week.lowerBound.description). This summary uses completed days only.
        Step days: \(completedSteps.count); daily average: \(completedSteps.isEmpty ? "no data" : Int(completedSteps.reduce(0, +) / Double(completedSteps.count)).formatted()).
        Water logged on \(waterDays.count) days.
        Recovery scores available: \(recovery.map(String.init).joined(separator: ", ")).
        """
        await coach.send("Suggest exactly one safe, small, measurable seven-day habit experiment based on these data. State the action and how to review it after seven days. Do not diagnose, promise outcomes, or invent data.", healthSummary: summary)
        if let reply = coach.turns.last(where: { $0.role == .assistant })?.text {
            preferences.update {
                $0.habitExperimentText = reply
                $0.habitExperimentStartedOn = nil
            }
        }
    }
}
