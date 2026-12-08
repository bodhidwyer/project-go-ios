import SwiftUI
import ProjectGoKit

/// The home screen. A strip of the last two weeks sits under the title;
/// every card below follows the day picked there: three scores, a plain
/// read of the day, activity, a timeline and body vitals.
struct TodayView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `nil` follows today, so the screen moves on by itself after midnight.
    @State private var pickedDay: DayKey?

    private var day: DayKey { pickedDay ?? activity.today }
    private var isToday: Bool { day == activity.today }

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.todayPath) {
            ScrollView {
                VStack(spacing: Space.s) {
                    header
                    if activity.access == .notDetermined {
                        HealthPrompt()
                    } else {
                        DayStrip(selection: $pickedDay)
                        rings
                            .padding(.vertical, Space.xs)
                        if isToday {
                            BriefCard()
                                .cardScrollEffect()
                        }
                        GroupLabel(title: "Activity")
                        StepsCard(day: day)
                            .cardScrollEffect()
                        HStack(alignment: .top, spacing: Space.s) {
                            WaterCard(day: day)
                            EnergyCard(day: day)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .cardScrollEffect()
                        GroupLabel(title: isToday ? "Your day so far" : "How the day went")
                        DayTimelineCard(day: day)
                            .cardScrollEffect()
                        GroupLabel(title: "Body")
                        VitalsGrid(day: day)
                        if isToday {
                            WalkCard()
                                .cardScrollEffect()
                        }
                    }
                }
                .padding(.horizontal, Space.m)
                .padding(.bottom, Space.xl)
            }
            .scrollIndicators(.hidden)
            .fixtureScrollAnchor()
            .background { AmbientBackdrop(tints: [theme.sleep, theme.recovery, theme.strain]) }
            .refreshable { await refreshAll() }
            .toolbar(.hidden, for: .navigationBar)
            .task(id: day) { await activity.loadDay(day) }
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .score(let kind, let day): ScoreDetailView(kind: kind, day: day)
                case .water: WaterView()
                case .plan: PlanView()
                case .streak: StreaksView()
                }
            }
        }
    }

    private func refreshAll() async {
        await activity.refresh()
        await scores.refresh(sleepNeed: preferences.snapshot.sleepNeedHours * 3_600, birthYear: preferences.snapshot.birthYear)
        await activity.loadDay(day, force: true)
    }

    private var streak: StreakSummary {
        StreakCalculator.summarise(
            completedDays: StreakCalculator.completedDays(values: activity.dailySteps, goals: preferences.snapshot.stepGoals),
            today: activity.today
        )
    }

    private var title: String {
        if isToday { return "Today" }
        if day == activity.today.adding(days: -1) { return "Yesterday" }
        return day.startDate().formatted(.dateTime.weekday(.wide))
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(day.startDate(), format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .textCase(.uppercase)
                Text(title)
                    .font(Typography.screenTitle)
                    .foregroundStyle(theme.primaryText)
                    .contentTransition(.interpolate)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            if !isToday {
                Button {
                    Haptics.tick()
                    withAnimation(Motion.resolve(Motion.swap, reduceMotion)) { pickedDay = nil }
                } label: {
                    Text("Today")
                        .font(.system(.subheadline, weight: .semibold))
                        .foregroundStyle(theme.primaryText)
                        .padding(.horizontal, Space.s)
                        .frame(minHeight: 36)
                        .glassSurface(in: Capsule(), interactive: true, fallback: theme.card)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CardButtonStyle())
                .accessibilityHint("Goes back to today")
                .transition(.opacity)
            }
            NavigationLink(value: TodayRoute.streak) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                    Text("\(streak.current)")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold).monospacedDigit())
                }
                .foregroundStyle(streak.current > 0 ? theme.strain : theme.secondaryText)
                .padding(.horizontal, Space.s)
                .frame(minHeight: 36)
                .glassSurface(in: Capsule(), interactive: true, fallback: theme.card)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(streak.isAtRiskToday
                ? "\(streak.current) day streak, reach today's goal to keep it"
                : "\(streak.current) day streak")
            .accessibilityHint("Shows your streak history")
        }
        .padding(.top, Space.s)
    }

    private var rings: some View {
        let scoresForDay = scores.days[day] ?? ScoresStore.Day()
        let recoveryCaption = isToday
            ? ScoreCopy.recoveryCaption(scores.recoveryState)
            : ScoreCopy.recoveryCaption(value: scoresForDay.recovery?.value)
        return HStack(spacing: Space.xs) {
            ringLink(.sleep, value: scoresForDay.sleep?.value, caption: ScoreCopy.sleepCaption(scoresForDay.sleep?.value))
            ringLink(.recovery, value: scoresForDay.recovery?.value, caption: recoveryCaption)
            ringLink(.strain, value: scoresForDay.strain?.value, caption: ScoreCopy.strainCaption(scoresForDay.strain?.value))
        }
    }

    private func ringLink(_ kind: ScoreKind, value: Int?, caption: String) -> some View {
        NavigationLink(value: TodayRoute.score(kind, isToday ? nil : day)) {
            LabelledScoreRing(kind: kind, value: value, caption: caption)
        }
        .buttonStyle(CardButtonStyle())
    }
}

extension View {
    /// Cards ease in slightly as they scroll onto the screen. Off with
    /// Reduce Motion.
    func cardScrollEffect() -> some View {
        modifier(CardScrollEffect())
    }
}

private struct CardScrollEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.animated(.smooth(duration: 0.35))) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.6)
                    .scaleEffect(phase.isIdentity ? 1 : 0.96, anchor: phase.value < 0 ? .bottom : .top)
            }
        }
    }
}
