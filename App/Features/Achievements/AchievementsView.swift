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

    private let columns = [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)]
    private let categories: [AchievementDefinition.Category] = [.steps, .streak, .water, .plan]

    var body: some View {
        let unlocked = AchievementHistory.unlocks(
            steps: activity.dailySteps,
            water: hydration.dailyTotals(in: activity.today.adding(days: -activity.historyDays)...activity.today),
            preferences: preferences.snapshot,
            planEvents: plans.milestones(steps: activity.dailySteps)
        )
        ScrollView {
            VStack(spacing: Space.s) {
                summary(unlocked)
                ForEach(categories, id: \.self) { category in
                    let badges = AchievementCatalogue.all.filter { $0.category == category }
                    if !badges.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: Space.m) {
                                CardTitle(title: category.title, symbol: category.symbol, tint: category.tint(theme)) {
                                    Text("\(badges.filter { unlocked[$0.id] != nil }.count) of \(badges.count)")
                                        .font(Typography.caption)
                                        .foregroundStyle(theme.secondaryText)
                                }
                                LazyVGrid(columns: columns, spacing: Space.m) {
                                    ForEach(badges) { badge in
                                        Button {
                                            selected = badge
                                        } label: {
                                            BadgeView(definition: badge, unlockedOn: unlocked[badge.id])
                                        }
                                        .buttonStyle(CardButtonStyle())
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.highlight, theme.activity, theme.hydration]) }
        .navigationTitle("Achievements")
        .sheet(item: $selected) { badge in
            BadgeDetail(definition: badge, unlockedOn: unlocked[badge.id])
                .presentationDetents([.medium])
                .environment(\.theme, theme)
        }
    }

    private func summary(_ unlocked: [String: DayKey]) -> some View {
        let total = AchievementCatalogue.all.count
        let latest = unlocked.max { $0.value < $1.value }.flatMap { entry in
            AchievementCatalogue.definition(id: entry.key).map { (badge: $0, day: entry.value) }
        }
        return Card {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(unlocked.count)")
                        .font(Typography.hero(44))
                        .foregroundStyle(theme.primaryText)
                    Text("of \(total) earned")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
                .accessibilityElement(children: .combine)
                ProgressCapsule(fraction: Double(unlocked.count) / Double(max(total, 1)), tint: theme.highlight, height: 7)
                if let latest {
                    Text("Latest: \(latest.badge.title), \(latest.day.startDate().formatted(.dateTime.day().month(.wide)))")
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Text("Badges come from your own history, so there's nothing to tick off by hand.")
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .padding(.top, Space.xs)
    }
}

extension AchievementDefinition.Category {
    var title: String {
        switch self {
        case .steps: "Steps"
        case .water: "Water"
        case .streak: "Streaks"
        case .plan: "Walking plans"
        }
    }

    var symbol: String {
        switch self {
        case .steps: "figure.walk"
        case .water: "drop.fill"
        case .streak: "flame.fill"
        case .plan: "map.fill"
        }
    }

    func tint(_ theme: Theme) -> Color {
        switch self {
        case .steps: theme.activity
        case .water: theme.hydration
        case .streak: theme.highlight
        case .plan: theme.recovery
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
    var size: CGFloat = 72

    @Environment(\.theme) private var theme

    var body: some View {
        let earned = unlockedOn != nil
        VStack(spacing: Space.xs) {
            BadgeMedallion(symbol: definition.symbol, tint: definition.category.tint(theme), earned: earned, size: size)
            Text(definition.title)
                .font(Typography.caption.weight(.semibold))
                .foregroundStyle(earned ? theme.primaryText : theme.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(definition.title)
        .accessibilityValue(earned ? "Earned" : "Not earned yet")
        .accessibilityHint(definition.detail)
        .accessibilityAddTraits(.isButton)
    }
}

/// A round medal. Earned ones glow in their colour; locked ones are a
/// dashed outline with the symbol faded and a small lock.
struct BadgeMedallion: View {
    let symbol: String
    let tint: Color
    let earned: Bool
    var size: CGFloat = 72
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack {
            if earned {
                Circle()
                    .fill(RadialGradient(
                        colors: [tint.opacity(theme.colorScheme == .dark ? 0.42 : 0.26), tint.opacity(0.08)],
                        center: .center, startRadius: 0, endRadius: size * 0.55
                    ))
                Circle()
                    .strokeBorder(
                        AngularGradient(colors: [tint.opacity(0.45), tint, tint.opacity(0.45)], center: .center),
                        lineWidth: max(2, size * 0.045)
                    )
                Image(systemName: symbol)
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(tint)
                    .shadow(color: tint.opacity(0.55), radius: size * 0.1)
            } else {
                Circle()
                    .fill(theme.primaryText.opacity(theme.colorScheme == .dark ? 0.05 : 0.04))
                Circle()
                    .strokeBorder(theme.secondaryText.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [3, 4]))
                Image(systemName: symbol)
                    .font(.system(size: size * 0.34, weight: .semibold))
                    .foregroundStyle(theme.tertiaryText.opacity(0.55))
                Image(systemName: "lock.fill")
                    .font(.system(size: size * 0.13, weight: .bold))
                    .foregroundStyle(theme.secondaryText)
                    .frame(width: size * 0.3, height: size * 0.3)
                    .background(theme.cardRaised, in: Circle())
                    .offset(x: size * 0.34, y: size * 0.34)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct BadgeDetail: View {
    let definition: AchievementDefinition
    let unlockedOn: DayKey?
    @Environment(\.theme) private var theme

    var body: some View {
        let tint = definition.category.tint(theme)
        VStack(spacing: Space.m) {
            BadgeMedallion(symbol: definition.symbol, tint: tint, earned: unlockedOn != nil, size: 112)
                .padding(.top, Space.l)
            Text(definition.title)
                .font(.system(.title2, weight: .bold))
                .foregroundStyle(theme.primaryText)
            Text(definition.detail)
                .font(Typography.body)
                .foregroundStyle(theme.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                if let unlockedOn {
                    Label("Earned \(unlockedOn.startDate().formatted(date: .long, time: .omitted))", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(tint)
                } else {
                    Label("Not earned yet", systemImage: "lock.fill")
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .font(.system(.subheadline, weight: .semibold))
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.xs)
            .glassSurface(in: Capsule(), fallback: theme.cardRaised)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AmbientBackdrop(tints: [tint, tint.opacity(0.5), theme.canvas]) }
    }
}
