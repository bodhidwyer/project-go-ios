import SwiftUI
import ProjectGoKit

struct WeeklyAIRecapView: View {
    private enum RecapPeriod: String, CaseIterable, Identifiable {
        case week, month
        var id: Self { self }
        var title: String { self == .week ? "Week" : "Month" }
        var kind: PeriodKind { self == .week ? .week : .month }
    }
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    /// The numbers the current recap was written from. Set by the button,
    /// so nothing is written until the person asks.
    @State private var recapPrompt: String?
    @State private var period: RecapPeriod = .week

    private var isPlus: Bool { services.plus.isUnlocked }
    private var dateRange: ClosedRange<DayKey> { Period.containing(activity.today, kind: period.kind).days }
    private var stepValues: [Double] { dateRange.days().compactMap { $0 < activity.today ? activity.dailySteps[$0] : nil } }
    private var waterValues: [Double] { dateRange.days().filter { $0 < activity.today }.map { hydration.total(on: $0) }.filter { $0 > 0 } }
    private var recoveryValues: [Int] { dateRange.days().compactMap { scores.days[$0]?.recovery?.value } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Label("Your \(period.title.lowercased()), in context", systemImage: "sparkles")
                            .font(Typography.sectionTitle)
                        Text("Generate an on-device recap from this \(period.title.lowercased())'s movement, hydration and available recovery scores. It uses Apple Intelligence when available and never calls a network API.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                        if isPlus {
                            Picker("Period", selection: $period) {
                                ForEach(RecapPeriod.allCases) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            Toggle("Include my weekly health summary", isOn: Binding(
                                get: { preferences.snapshot.coachSharesHealthSummary },
                                set: { value in preferences.update { $0.coachSharesHealthSummary = value } }
                            ))
                            .font(Typography.label)
                            Button {
                                Haptics.commit()
                                recapPrompt = periodSummary
                            } label: {
                                Text("Write my \(period.title.lowercased()) recap")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
                            .disabled(!preferences.snapshot.coachSharesHealthSummary || recapPrompt == periodSummary)
                        } else {
                            NavigationLink {
                                StoreView(feature: .weeklyRecap)
                            } label: {
                                Label("Unlock weekly AI recap · Plus", systemImage: "lock.fill")
                            }
                        }
                    }
                }

                if isPlus {
                    Card {
                        VStack(alignment: .leading, spacing: Space.s) {
                            Text("This \(period.title.lowercased())'s sources").font(Typography.sectionTitle)
                            sourceLine("Steps", stepValues.isEmpty ? "No completed days recorded" : "\(Int(stepValues.reduce(0, +) / Double(stepValues.count)).formatted()) average across \(stepValues.count) days")
                            sourceLine("Water", waterValues.isEmpty ? "No logged water yet" : "\(VolumeFormat.short(waterValues.reduce(0, +) / Double(waterValues.count), preferences.snapshot.volumeUnit)) average across \(waterValues.count) logged days")
                            sourceLine("Recovery", recoveryValues.isEmpty ? "No recovery scores available" : "\(recoveryValues.reduce(0, +) / recoveryValues.count)% average across \(recoveryValues.count) days")
                        }
                    }
                }

                if isPlus, let recapPrompt {
                    Card {
                        VStack(alignment: .leading, spacing: Space.s) {
                            Label("Your \(period.title.lowercased())", systemImage: "apple.intelligence").font(Typography.sectionTitle)
                            AIWrittenText(task: recapTask, prompt: recapPrompt, fallback: plainRecap)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                Text(OnDeviceAI.statusLine)
                    .font(Typography.caption)
                    .foregroundStyle(theme.tertiaryText)
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m)
        }
        .background { AmbientBackdrop(tints: [theme.recovery, theme.activity, theme.sleep]) }
        .navigationTitle("Coach recap")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
    }

    private func sourceLine(_ title: String, _ value: String) -> some View {
        LabeledContent(title, value: value).font(Typography.caption)
    }

    private var recapTask: String {
        "Write a short, encouraging recap of the person's \(period.title.lowercased()) in three or four sentences, using only these measurements. Name one real pattern and one gentle next step. Address them as you."
    }

    /// The period's numbers in plain lines, for the model.
    private var periodSummary: String {
        """
        \(period.title) starting \(dateRange.lowerBound.description). These are period aggregates, not today's readings.
        Completed step days: \(stepValues.count). Average steps on completed days: \(stepValues.isEmpty ? "no data" : Int(stepValues.reduce(0, +) / Double(stepValues.count)).formatted()).
        Logged-water days: \(waterValues.count). Average logged water: \(waterValues.isEmpty ? "no data" : VolumeFormat.short(waterValues.reduce(0, +) / Double(waterValues.count), preferences.snapshot.volumeUnit)).
        Available recovery scores: \(recoveryValues.isEmpty ? "none" : recoveryValues.map(String.init).joined(separator: ", ")).
        """
    }

    /// What iPhones without Apple Intelligence see: the same numbers,
    /// said plainly.
    private var plainRecap: String {
        var parts: [String] = []
        if !stepValues.isEmpty {
            parts.append("You averaged \(Int(stepValues.reduce(0, +) / Double(stepValues.count)).formatted()) steps across \(stepValues.count) days.")
        }
        if !waterValues.isEmpty {
            parts.append("You logged water on \(waterValues.count) days, \(VolumeFormat.short(waterValues.reduce(0, +) / Double(waterValues.count), preferences.snapshot.volumeUnit)) on average.")
        }
        if !recoveryValues.isEmpty {
            parts.append("Recovery averaged \(recoveryValues.reduce(0, +) / recoveryValues.count)%.")
        }
        return parts.isEmpty ? "There isn't enough data from this \(period.title.lowercased()) yet." : parts.joined(separator: " ")
    }
}
