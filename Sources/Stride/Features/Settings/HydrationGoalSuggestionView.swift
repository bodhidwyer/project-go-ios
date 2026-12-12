import SwiftUI
import ProjectGoKit

struct HydrationGoalSuggestionView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme
    @State private var applied = false

    private var isPlus: Bool { services.plus.isUnlocked }
    private var recentDays: [DayKey] {
        let today = DayKey(.now)
        return (today.adding(days: -7)...today.adding(days: -1)).days()
    }
    private var loggedValues: [Double] { recentDays.map { hydration.total(on: $0) }.filter { $0 > 0 } }
    private var average: Double? { loggedValues.isEmpty ? nil : loggedValues.reduce(0, +) / Double(loggedValues.count) }
    private var suggestedGoal: Double? {
        guard let average else { return nil }
        let increment = GoalLimits.waterIncrementMillilitres
        return GoalLimits.clampWater((average / increment).rounded() * increment)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Label("A goal that follows your routine", systemImage: "drop.circle")
                            .font(Typography.sectionTitle)
                        Text("Stride looks at your completed water logs from the last seven days and suggests a rounded goal near your own average. It doesn't estimate medical needs.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                        if isPlus {
                            if let average, let suggestedGoal {
                                HStack(alignment: .firstTextBaseline) {
                                    Metric(value: VolumeFormat.short(suggestedGoal, preferences.snapshot.volumeUnit), unit: nil, label: "Suggested daily goal")
                                    Spacer()
                                    Text("\(loggedValues.count) days")
                                        .font(Typography.caption)
                                        .foregroundStyle(theme.tertiaryText)
                                }
                                Text("Recent average: \(VolumeFormat.short(average, preferences.snapshot.volumeUnit)) per logged day")
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.secondaryText)
                                Button(applied ? "Goal updated" : "Use this goal") {
                                    preferences.setWaterGoal(suggestedGoal)
                                    applied = true
                                    Haptics.commit()
                                }
                                .buttonStyle(PrimaryButtonStyle(tint: theme.hydration))
                                .disabled(applied || suggestedGoal == preferences.waterGoal())
                            } else {
                                Text("Log water on a few days first. Stride needs at least one completed day to suggest a goal.")
                                    .font(Typography.label)
                                    .foregroundStyle(theme.secondaryText)
                            }
                        } else {
                            NavigationLink {
                                StoreView(feature: .hydrationSuggestions)
                            } label: {
                                Label("Unlock with Stride Plus", systemImage: "lock.fill")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.m)
        }
        .background { AmbientBackdrop(tints: [theme.hydration, theme.recovery]) }
        .navigationTitle("Adaptive hydration")
        .navigationBarTitleDisplayMode(.inline)
        .task { await services.purchases.load() }
    }
}
