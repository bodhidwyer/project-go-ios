import SwiftUI
import ProjectGoKit

/// Badges earned from recorded history. Unlock dates are recomputed from the
/// data each time, so they never drift and can't be gamed by editing a flag.
struct AchievementsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(PlanStore.self) private var plans
    @Environment(\.theme) private var theme

    @State private var selected: AchievementDefinition?

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: Space.m)]

    var body: some View {
        let unlocked = AchievementHistory.unlocks(
            steps: activity.dailySteps,
            water: hydration.dailyTotals(in: activity.today.adding(days: -activity.historyDays)...activity.today),
            preferences: preferences.snapshot,
            planEvents: plans.milestones(steps: activity.dailySteps)
        )
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("\(unlocked.count) of \(AchievementCatalogue.all.count) earned")
                    .font(Typography.label)
                    .foregroundStyle(theme.canvasSecondaryText)
                LazyVGrid(columns: columns, spacing: Space.l) {
                    ForEach(AchievementCatalogue.all) { badge in
                        Button {
                            selected = badge
                        } label: {
                            BadgeView(definition: badge, unlockedOn: unlocked[badge.id])
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
        .navigationTitle("Achievements")
        .sheet(item: $selected) { badge in
            BadgeDetail(definition: badge, unlockedOn: unlocked[badge.id])
                .presentationDetents([.medium])
                .environment(\.theme, theme)
        }
    }
}

/// Builds the evaluator's input from the app's stores.
enum AchievementHistory {
    static func unlocks(steps: [DayKey: Double], water: [DayKey: Double], preferences: PreferencesSnapshot, planEvents: [String: DayKey]) -> [String: DayKey] {
        let days = Set(steps.keys).union(water.keys)
        let records = days.map { day in
            DayRecord(
                day: day,
                steps: steps[day],
                stepGoal: preferences.stepGoals.goal(on: day),
                waterMillilitres: water[day] ?? 0,
                waterGoal: preferences.waterGoals.goal(on: day)
            )
        }
        return AchievementEvaluator.unlocks(records: records, planEvents: planEvents)
    }
}

struct BadgeView: View {
    let definition: AchievementDefinition
    let unlockedOn: DayKey?

    @Environment(\.theme) private var theme

    var body: some View {
        let earned = unlockedOn != nil
        VStack(spacing: Space.s) {
            ZStack {
                Hexagon()
                    .fill(earned ? tint : theme.sheet)
                Hexagon()
                    .strokeBorder(earned ? tint : theme.rule, lineWidth: 2)
                Image(systemName: earned ? definition.symbol : "lock.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(earned ? theme.onAccent : theme.secondaryText)
            }
            .frame(width: 84, height: 92)
            Text(definition.title)
                .font(Typography.caption.weight(.bold))
                .foregroundStyle(earned ? theme.canvasText : theme.canvasSecondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(definition.title)
        .accessibilityValue(earned ? "Earned" : "Not earned yet")
        .accessibilityHint(definition.detail)
        .accessibilityAddTraits(.isButton)
    }

    private var tint: Color {
        switch definition.category {
        case .steps: theme.activity
        case .water: theme.hydration
        case .streak: theme.highlight
        case .plan: theme.success
        }
    }
}

private struct BadgeDetail: View {
    let definition: AchievementDefinition
    let unlockedOn: DayKey?
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: Space.l) {
            BadgeView(definition: definition, unlockedOn: unlockedOn)
                .accessibilityHidden(true)
            Text(definition.detail)
                .font(Typography.label)
                .foregroundStyle(theme.canvasText)
                .multilineTextAlignment(.center)
            if let unlockedOn {
                Text("Earned \(unlockedOn.startDate().formatted(date: .long, time: .omitted))")
                    .font(Typography.caption)
                    .foregroundStyle(theme.canvasSecondaryText)
            } else {
                Text("Not earned yet")
                    .font(Typography.caption)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
    }
}

/// Pointed-top hexagon, the badge outline.
struct Hexagon: InsettableShape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let points = [
            CGPoint(x: r.midX, y: r.minY),
            CGPoint(x: r.maxX, y: r.minY + r.height * 0.25),
            CGPoint(x: r.maxX, y: r.minY + r.height * 0.75),
            CGPoint(x: r.midX, y: r.maxY),
            CGPoint(x: r.minX, y: r.minY + r.height * 0.75),
            CGPoint(x: r.minX, y: r.minY + r.height * 0.25),
        ]
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> Hexagon {
        var copy = self
        copy.inset += amount
        return copy
    }
}
