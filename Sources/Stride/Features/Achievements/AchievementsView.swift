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
    /// The earned count runs up from zero on arrival.
    @State private var counted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let categories: [AchievementDefinition.Category] = [.steps, .streak, .water, .plan]

    var body: some View {
        let unlocked = AchievementHistory.unlocks(
            steps: activity.dailySteps,
            water: hydration.dailyTotals(in: activity.today.adding(days: -activity.historyDays)...activity.today),
            preferences: preferences.snapshot,
            planEvents: plans.milestones(steps: activity.dailySteps)
        )
        ScrollView {
            // Cards rise in, then each card's medals pop in one by one and
            // the earned ones catch the light.
            VStack(spacing: Space.s) {
                summary(unlocked)
                    .entrance(0)
                ForEach(Array(categories.enumerated()), id: \.element) { section, category in
                    let badges = AchievementCatalogue.all.filter { $0.category == category }
                    if !badges.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: Space.m) {
                                CardTitle(title: category.title, symbol: category.symbol, tint: category.tint(theme)) {
                                    Text("\(badges.filter { unlocked[$0.id] != nil }.count) of \(badges.count)")
                                        .font(Typography.caption)
                                        .foregroundStyle(theme.secondaryText)
                                }
                                BadgeGrid(columns: 3, spacing: Space.s, rowSpacing: Space.m) {
                                    ForEach(Array(badges.enumerated()), id: \.element.id) { index, badge in
                                        Button {
                                            Haptics.tick()
                                            selected = badge
                                        } label: {
                                            BadgeView(
                                                definition: badge,
                                                unlockedOn: unlocked[badge.id],
                                                shineDelay: 0.6 + Double(section) * 0.15 + Double(index) * 0.08
                                            )
                                        }
                                        .buttonStyle(CardButtonStyle())
                                        .entrance(section * 3 + index + 2, style: .pop)
                                    }
                                }
                            }
                        }
                        .entrance(section + 1)
                    }
                }
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.highlight, theme.activity, theme.hydration]) }
        .navigationTitle("Achievements")
        .task { await playDemo(unlocked: unlocked) }
        .sheet(item: $selected) { badge in
            BadgeDetail(definition: badge, unlockedOn: unlocked[badge.id])
                .presentationDetents([.medium])
                .environment(\.theme, theme)
        }
    }

    /// Motion recordings only (`-PGDemo medal` in a Debug build).
    private func playDemo(unlocked: [String: DayKey]) async {
        #if DEBUG
        guard DemoScript.name == "medal" else { return }
        guard await DemoScript.wait(3.2) else { return }
        selected = AchievementCatalogue.all.first { unlocked[$0.id] != nil } ?? AchievementCatalogue.all.first
        #endif
    }

    private func summary(_ unlocked: [String: DayKey]) -> some View {
        let total = AchievementCatalogue.all.count
        let latest = unlocked.max { $0.value < $1.value }.flatMap { entry in
            AchievementCatalogue.definition(id: entry.key).map { (badge: $0, day: entry.value) }
        }
        return Card {
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    CountingText(value: counted ? Double(unlocked.count) : 0)
                        .font(Typography.hero(44))
                        .foregroundStyle(theme.primaryText)
                        // Steps can land after the screen opens; count on from there.
                        .animation(Motion.resolve(Motion.fill, reduceMotion), value: unlocked.count)
                    Text("of \(total) earned")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
                .accessibilityElement(children: .combine)
                ProgressCapsule(fraction: Double(unlocked.count) / Double(max(total, 1)), tint: theme.highlight, height: 7, fillsOnAppear: true, delay: 0.2)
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
        .onAppear {
            guard !counted else { return }
            withAnimation(Motion.resolve(Motion.fill.delay(0.2), reduceMotion)) { counted = true }
        }
    }
}

/// Badges in equal columns. A short last row sits in the middle instead of
/// hanging off the left edge, so four badges read as three plus one.
private struct BadgeGrid: Layout {
    var columns: Int
    var spacing: CGFloat
    var rowSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width
        let heights = rowHeights(width: width, subviews: subviews)
        let total = heights.reduce(0, +) + rowSpacing * CGFloat(max(heights.count - 1, 0))
        return CGSize(width: width, height: total)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = columnWidth(bounds.width)
        let heights = rowHeights(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        for (row, indices) in rows(subviews.count).enumerated() {
            let rowWidth = CGFloat(indices.count) * column + CGFloat(indices.count - 1) * spacing
            var x = bounds.minX + (bounds.width - rowWidth) / 2
            for index in indices {
                // Centred in its column, as a grid cell would be.
                subviews[index].place(at: CGPoint(x: x + column / 2, y: y), anchor: .top, proposal: ProposedViewSize(width: column, height: heights[row]))
                x += column + spacing
            }
            y += heights[row] + rowSpacing
        }
    }

    private func columnWidth(_ width: CGFloat) -> CGFloat {
        max(0, (width - spacing * CGFloat(columns - 1)) / CGFloat(columns))
    }

    private func rows(_ count: Int) -> [[Int]] {
        stride(from: 0, to: count, by: columns).map { Array($0..<min($0 + columns, count)) }
    }

    private func rowHeights(width: CGFloat, subviews: Subviews) -> [CGFloat] {
        let proposal = ProposedViewSize(width: columnWidth(width), height: nil)
        return rows(subviews.count).map { indices in
            indices.map { subviews[$0].sizeThatFits(proposal).height }.max() ?? 0
        }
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
                stepGoal: Double(preferences.stepGoal(on: day)),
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
    /// When the light crosses an earned medal. `nil` for no shine.
    var shineDelay: Double? = nil

    @Environment(\.theme) private var theme

    var body: some View {
        let earned = unlockedOn != nil
        VStack(spacing: Space.xs) {
            BadgeMedallion(symbol: definition.symbol, tint: definition.category.tint(theme), earned: earned, size: size)
                .modifier(MedalShine(delay: earned ? shineDelay : nil))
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

/// Shines a medal once, if it has a delay to shine at.
private struct MedalShine: ViewModifier {
    let delay: Double?

    func body(content: Content) -> some View {
        if let delay {
            content.shine(in: Circle(), delay: delay)
        } else {
            content
        }
    }
}

private struct BadgeDetail: View {
    let definition: AchievementDefinition
    let unlockedOn: DayKey?
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The medal turns to face you as the sheet comes up.
    @State private var turned = false

    var body: some View {
        let tint = definition.category.tint(theme)
        VStack(spacing: Space.m) {
            BadgeMedallion(symbol: definition.symbol, tint: tint, earned: unlockedOn != nil, size: 112)
                .rotation3DEffect(.degrees(turned || reduceMotion ? 0 : -88), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .scaleEffect(turned || reduceMotion ? 1 : 0.7)
                .modifier(MedalShine(delay: unlockedOn != nil ? 0.75 : nil))
                .padding(.top, Space.l)
                .onAppear {
                    guard !turned, !reduceMotion else { return }
                    withAnimation(.spring(response: 0.85, dampingFraction: 0.62).delay(0.12)) { turned = true }
                }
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
