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
    /// Rings and cards zoom open into their screens and shrink back.
    @Namespace private var zoom

    private var day: DayKey { pickedDay ?? activity.today }
    private var isToday: Bool { day == activity.today }

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.todayPath) {
            ScrollView {
                // Sections arrive top to bottom on first launch: the strip,
                // then the rings filling one after another, then the cards.
                VStack(spacing: Space.s) {
                    header
                        .entrance(0)
                    if activity.access == .notDetermined {
                        HealthPrompt()
                            .entrance(1)
                    } else {
                        DayStrip(selection: $pickedDay)
                            .entrance(1)
                        rings
                            .padding(.vertical, Space.xs)
                            .entrance(2)
                        ForEach(Array(visibleSections.enumerated()), id: \.element) { index, section in
                            sectionView(section)
                                .cardScrollEffect()
                                .entrance(index + 3)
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
                destination(route)
                    .navigationTransition(.zoom(sourceID: route, in: zoom))
            }
        }
        // On the stack, not the scroll view: the scroll view leaves the
        // screen when the demo pushes, which would cancel the script.
        .task { await playDemo() }
    }

    @ViewBuilder
    private func destination(_ route: TodayRoute) -> some View {
        switch route {
        case .score(let kind, let day): ScoreDetailView(kind: kind, day: day)
        case .water: WaterView()
        case .plan: PlanView()
        case .streak: StreaksView()
        }
    }

    private var visibleSections: [TodaySection] {
        preferences.snapshot.todaySections.filter { isToday || ($0 != .brief && $0 != .focus && $0 != .walk) }
    }

    @ViewBuilder
    private func sectionView(_ section: TodaySection) -> some View {
        switch section {
        case .brief:
            if isToday { BriefCard() }
        case .focus:
            if isToday { DailyFocusCard() }
        case .activity:
            VStack(spacing: Space.s) {
                GroupLabel(title: "Activity")
                StepsCard(day: day)
                HStack(alignment: .top, spacing: Space.s) {
                    WaterCard(day: day, zoom: zoom)
                    EnergyCard(day: day)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        case .timeline:
            VStack(spacing: Space.s) {
                GroupLabel(title: isToday ? "Your day so far" : "How the day went")
                DayTimelineCard(day: day)
            }
        case .body:
            VStack(spacing: Space.s) {
                GroupLabel(title: "Body")
                VitalsGrid(day: day)
            }
        case .walk:
            if isToday {
                VStack(spacing: Space.s) {
                    WalkCard(zoom: zoom)
                    RecordWalkButton()
                }
            }
        }
    }

    /// Motion recordings only (`-PGDemo zoom` or `days` in a Debug build).
    private func playDemo() async {
        #if DEBUG
        guard let script = DemoScript.name, ["zoom", "days"].contains(script) else { return }
        // Wait for the scores (up to ten seconds), so the zooms and day
        // changes are filmed with the rings full rather than empty.
        var waited = 0.0
        while !scores.hasLoaded, waited < 10 {
            guard await DemoScript.wait(0.25) else { return }
            waited += 0.25
        }
        switch script {
        case "zoom":
            for route in [TodayRoute.score(.recovery), .water, .streak] {
                guard await DemoScript.wait(2.6) else { return }
                router.todayPath.append(route)
                guard await DemoScript.wait(2.8) else { return }
                router.todayPath.removeAll()
            }
        case "days":
            for offset in [-1, -4, -2, 0] {
                guard await DemoScript.wait(offset == -1 ? 2.6 : 1.6) else { return }
                withAnimation(Motion.resolve(Motion.glide, reduceMotion)) {
                    pickedDay = offset == 0 ? nil : activity.today.adding(days: offset)
                }
            }
        default:
            break
        }
        #endif
    }

    private func refreshAll() async {
        await activity.refresh()
        await scores.refresh(sleepNeed: preferences.snapshot.sleepNeedHours * 3_600, birthYear: preferences.snapshot.birthYear)
        await activity.loadDay(day, force: true)
    }

    private var streak: StreakSummary {
        activity.streak(goalForDay: preferences.stepGoal(on:), graceDay: preferences.snapshot.streakGraceAppliedTo)
    }

    private var title: String {
        if isToday { return "Today" }
        if day == activity.today.adding(days: -1) { return "Yesterday" }
        return day.startDate().formatted(.dateTime.weekday(.wide))
    }

    private var header: some View {
        // Read once: working out the streak walks the whole step history,
        // and the badge below needs it half a dozen times.
        let streak = self.streak
        // A dash until the step history lands, not a streak of zero.
        let counting = activity.isFirstLoadPending
        return HStack(alignment: .bottom) {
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
                    withAnimation(Motion.resolve(Motion.glide, reduceMotion)) { pickedDay = nil }
                } label: {
                    Text("Today")
                        .font(.app(.subheadline, weight: .semibold))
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
                        .symbolEffect(.bounce, value: streak.current)
                    Text(counting ? "–" : "\(streak.current)")
                        .font(.app(.subheadline, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText(value: Double(streak.current)))
                        .animation(Motion.resolve(Motion.settle, reduceMotion), value: streak.current)
                        .animation(Motion.resolve(Motion.settle, reduceMotion), value: counting)
                }
                .foregroundStyle(streak.current > 0 ? theme.strain : theme.secondaryText)
                .padding(.horizontal, Space.s)
                .frame(minHeight: 36)
                .glassSurface(in: Capsule(), interactive: true, fallback: theme.card)
                .zoomSource(TodayRoute.streak, in: zoom, cornerRadius: 18)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(counting
                ? "Streak, loading"
                : streak.isAtRiskToday
                    ? "\(streak.current) day streak, reach today's goal to keep it"
                    : "\(streak.current) day streak")
            .accessibilityHint("Shows your streak history")
        }
        .padding(.top, Space.s)
    }

    private var rings: some View {
        let scoresForDay = scores.days[day] ?? ScoresStore.Day()
        // While the first load runs the captions stay empty, so the rings
        // don't say "No data" a moment before they fill.
        let pending = scores.isFirstLoadPending(access: activity.access)
        let recoveryCaption = isToday
            ? ScoreCopy.recoveryCaption(scores.recoveryState)
            : ScoreCopy.recoveryCaption(value: scoresForDay.recovery?.value)
        return HStack(spacing: Space.xs) {
            ringLink(.sleep, value: scoresForDay.sleep?.value, caption: pending ? "" : ScoreCopy.sleepCaption(scoresForDay.sleep?.value))
            ringLink(.recovery, value: scoresForDay.recovery?.value, caption: pending ? "" : recoveryCaption)
            ringLink(.strain, value: scoresForDay.strain?.value, caption: pending ? "" : ScoreCopy.strainCaption(scoresForDay.strain?.value))
        }
    }

    /// Each ring opens its score with a zoom. On first launch the three
    /// fill one after another, just after the row rises in.
    private func ringLink(_ kind: ScoreKind, value: Int?, caption: String) -> some View {
        let route = TodayRoute.score(kind, isToday ? nil : day)
        let order = ScoreKind.allCases.firstIndex(of: kind) ?? 0
        return NavigationLink(value: route) {
            LabelledScoreRing(kind: kind, value: value, caption: caption, delay: 0.25 + Double(order) * 0.12)
                .zoomSource(route, in: zoom)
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
