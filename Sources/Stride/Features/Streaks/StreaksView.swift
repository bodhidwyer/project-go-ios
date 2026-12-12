import SwiftUI
import ProjectGoKit

/// Step-goal streaks: today's progress around the current streak, the last
/// twelve weeks at a glance, and every run of two days or more.
struct StreaksView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 196
    @State private var showsAllRuns = false
    /// The hero ring and the streak count start at zero and fill on arrival.
    @State private var heroFilled = false
    /// Past runs listed before "Show all".
    private let shortList = 6

    private let calendar = Calendar.current

    var body: some View {
        let summary = self.summary
        // Opened straight after launch, the step history may not be in yet.
        // Until it is, the screen says nothing rather than "start a streak".
        let pending = activity.isFirstLoadPending
        ScrollView {
            VStack(spacing: Space.s) {
                hero(summary, pending: pending)
                    .padding(.top, Space.m)
                    .padding(.bottom, Space.s)
                HStack(spacing: Space.s) {
                    StreakStat(value: summary.longest > 0 ? "\(summary.longest)" : "–", unit: "days", label: "Longest streak", symbol: "trophy.fill", tint: theme.activity)
                    StreakStat(value: pending ? "–" : "\(goalDaysThisYear)", unit: "days", label: "Goal met this year", symbol: "checkmark.seal.fill", tint: theme.recovery)
                }
                .entrance(1)
                graceCard
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        CardTitle(title: "Last 12 weeks", symbol: "calendar", tint: theme.activity)
                        StreakGrid(
                            weeks: 12,
                            today: activity.today,
                            steps: activity.dailySteps,
                            goalForDay: preferences.stepGoal(on:),
                            graceDay: preferences.snapshot.streakGraceAppliedTo
                        )
                        GridLegend()
                    }
                }
                .entrance(2)
                history(summary, pending: pending)
                    .entrance(3)
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .scrollIndicators(.hidden)
        .fixtureScrollAnchor()
        .background { AmbientBackdrop(tints: [theme.activity, theme.highlight, theme.canvas]) }
        .navigationTitle("Streak")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    AchievementsView()
                } label: {
                    Image(systemName: "rosette")
                }
                .accessibilityLabel("Achievements")
            }
        }
        .onAppear { earnGraceTokenIfNeeded() }
        .onChange(of: activity.dailySteps) { _, _ in earnGraceTokenIfNeeded() }
    }

    private var summary: StreakSummary {
        activity.streak(goalForDay: preferences.stepGoal(on:), graceDay: preferences.snapshot.streakGraceAppliedTo)
    }

    private var graceDayEligibleForUse: DayKey? {
        let missedDay = activity.today.adding(days: -1, calendar: calendar)
        guard preferences.snapshot.hasStreakGraceToken, activity.access == .requested,
              let value = activity.dailySteps[missedDay],
              !GoalProgress(value: value, goal: Double(preferences.stepGoal(on: missedDay))).isComplete else { return nil }
        var run = 0
        for offset in 2...15 {
            let day = activity.today.adding(days: -offset, calendar: calendar)
            guard let steps = activity.dailySteps[day],
                  GoalProgress(value: steps, goal: Double(preferences.stepGoal(on: day))).isComplete else { break }
            run += 1
        }
        return run >= 7 ? missedDay : nil
    }

    @ViewBuilder
    private var graceCard: some View {
        if let applied = preferences.snapshot.streakGraceAppliedTo {
            Card {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Label("Grace token used on \(applied.startDate(in: calendar).formatted(date: .abbreviated, time: .omitted))", systemImage: "sparkles")
                        .font(Typography.label.weight(.semibold)).foregroundStyle(theme.highlight)
                    Text("The streak view counts that day for consistency. Your Health step history stays unchanged.")
                        .font(Typography.caption).foregroundStyle(theme.secondaryText)
                }
            }
        } else if preferences.snapshot.hasStreakGraceToken {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    Label("One-day grace token", systemImage: "sparkles")
                        .font(Typography.label.weight(.semibold)).foregroundStyle(theme.highlight)
                    if let day = graceDayEligibleForUse {
                        Text("Seven goal days earned this token. Use it to cover yesterday and keep your displayed streak going?")
                            .font(Typography.caption).foregroundStyle(theme.secondaryText)
                        Button("Use token for yesterday") {
                            preferences.update { $0.streakGraceAppliedTo = day }
                            Haptics.commit()
                        }
                        .buttonStyle(ChipButtonStyle(tint: theme.highlight, label: theme.onAccent))
                    } else {
                        Text("Seven consecutive goal days earned this token. It can cover one missed day.")
                            .font(Typography.caption).foregroundStyle(theme.secondaryText)
                    }
                }
            }
        }
    }

    private func earnGraceTokenIfNeeded() {
        guard preferences.snapshot.streakGraceEarnedOn == nil, activity.access == .requested else { return }
        var run = 0
        for offset in 1...20 {
            let day = activity.today.adding(days: -offset, calendar: calendar)
            guard let steps = activity.dailySteps[day],
                  GoalProgress(value: steps, goal: Double(preferences.stepGoal(on: day))).isComplete else { run = 0; continue }
            run += 1
            if run == 7 {
                preferences.update { $0.streakGraceEarnedOn = activity.today }
                return
            }
        }
    }

    private var todayProgress: GoalProgress {
        GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal()))
    }

    private var goalDaysThisYear: Int {
        let year = calendar.component(.year, from: activity.today.startDate(in: calendar))
        return activity.dailySteps.filter { day, steps in
            calendar.component(.year, from: day.startDate(in: calendar)) == year
                && GoalProgress(value: steps, goal: Double(preferences.stepGoal(on: day))).isComplete
        }.count
    }

    /// The streak inside a ring that fills with today's steps, so the
    /// number and what it takes to keep it sit in one place.
    private func hero(_ summary: StreakSummary, pending: Bool) -> some View {
        VStack(spacing: Space.s) {
            ZStack {
                Circle()
                    .stroke(theme.activity.opacity(theme.colorScheme == .dark ? 0.16 : 0.14), lineWidth: 16)
                    .padding(8)
                RingArc(progress: heroFilled ? todayProgress.fraction : 0, tint: theme.activity, lineWidth: 16)
                    .padding(8)
                    .animation(reduceMotion ? nil : Motion.fill, value: todayProgress.fraction)
                VStack(spacing: 0) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: ringSize * 0.1, weight: .semibold))
                        .foregroundStyle(summary.current > 0 ? theme.highlight : theme.tertiaryText)
                        .symbolEffect(.bounce, value: summary.current)
                        .symbolEffect(.bounce, value: heroFilled)
                    // Counts up with the ring on the way in, and again if
                    // the step history lands after the screen has opened.
                    CountingText(value: heroFilled ? Double(summary.current) : 0)
                        .font(Typography.hero(ringSize * 0.3))
                        .foregroundStyle(theme.primaryText)
                        .animation(Motion.resolve(Motion.fill, reduceMotion), value: summary.current)
                    Text("day streak")
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .frame(width: ringSize, height: ringSize)
            .onAppear {
                guard !heroFilled else { return }
                withAnimation(Motion.resolve(Motion.fill.delay(0.25), reduceMotion)) { heroFilled = true }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Current streak")
            .accessibilityValue("\(summary.current) days. Today's steps are \(todayProgress.percent) percent of the goal.")

            Text(pending ? " " : statusLine(summary))
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(summary.isAtRiskToday ? theme.primaryText : theme.success)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Space.l)
                .contentTransition(.opacity)
                .animation(Motion.resolve(Motion.settle, reduceMotion), value: pending)
        }
    }

    private func statusLine(_ summary: StreakSummary) -> String {
        let remaining = max(0, preferences.stepGoal() - Int(activity.todaySteps ?? 0))
        if summary.isAtRiskToday {
            return "\(remaining.formatted()) more steps today keeps it going."
        }
        if summary.current > 0 {
            return "Today counts. Tomorrow makes it \(summary.current + 1)."
        }
        if remaining == 0 {
            return "Goal reached today."
        }
        return "Reach \(preferences.stepGoal().formatted()) steps today to start a streak."
    }

    private func history(_ summary: StreakSummary, pending: Bool) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Past streaks", symbol: "flame", tint: theme.highlight)
                if pending {
                    // Redacted, so it shows as a grey line where the runs will go.
                    Text("Earlier streaks go here")
                        .font(Typography.label)
                        .redacted(reason: .placeholder)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityLabel("Loading")
                } else if summary.history.isEmpty {
                    Text("Runs of two days or more will show up here.")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                } else {
                    let runs = showsAllRuns ? summary.history : Array(summary.history.prefix(shortList))
                    ForEach(Array(runs.enumerated()), id: \.element.start) { index, run in
                        let isBest = run.length == summary.longest
                        HStack(alignment: .center, spacing: Space.s) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(runDates(run))
                                    .font(Typography.label)
                                    .foregroundStyle(theme.primaryText)
                                ProgressCapsule(
                                    fraction: Double(run.length) / Double(max(summary.longest, 1)),
                                    tint: isBest ? theme.highlight : theme.activity,
                                    height: 5,
                                    fillsOnAppear: true,
                                    delay: 0.35 + Motion.stagger(index, step: 0.06)
                                )
                            }
                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text("\(run.length)")
                                    .font(Typography.metricSmall)
                                    .foregroundStyle(isBest ? theme.highlight : theme.primaryText)
                                Text("days")
                                    .font(Typography.caption)
                                    .foregroundStyle(theme.secondaryText)
                            }
                            .frame(minWidth: 64, alignment: .trailing)
                        }
                        .padding(.vertical, 2)
                        .transition(.rise)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(runDates(run))
                        .accessibilityValue("\(run.length) days\(isBest ? ", your longest" : "")")
                    }
                    if summary.history.count > shortList {
                        Button {
                            withAnimation(Motion.resolve(Motion.swap, reduceMotion)) { showsAllRuns.toggle() }
                        } label: {
                            Text(showsAllRuns ? "Show fewer" : "Show all \(summary.history.count)")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(theme.primaryText)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .glassSurface(in: Capsule(), interactive: true, fallback: theme.cardRaised)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, Space.xxs)
                    }
                }
            }
        }
    }

    private func runDates(_ run: StreakRun) -> String {
        let start = run.start.startDate(in: calendar)
        let end = run.end.startDate(in: calendar)
        return (start..<end.addingTimeInterval(1)).formatted(.interval.day().month(.abbreviated).year())
    }
}

/// A small tile with a number, as on the You tab.
private struct StreakStat: View {
    let value: String
    let unit: String
    let label: String
    let symbol: String
    let tint: Color
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Space.s) {
            Image(systemName: symbol)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(Typography.metricSmall)
                        .foregroundStyle(theme.primaryText)
                        .contentTransition(.numericText())
                        .animation(Motion.resolve(Motion.settle, reduceMotion), value: value)
                    Text(unit)
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                Text(label)
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface(in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous), fallback: theme.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(value) \(unit)")
    }
}

/// What the grid's shades mean.
private struct GridLegend: View {
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: Space.s) {
            item(StreakGrid.shade(for: .met, theme: theme), "Goal met")
            item(StreakGrid.shade(for: .grace, theme: theme), "Grace")
            item(StreakGrid.shade(for: .missed(0.5), theme: theme), "Part way")
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(StreakGrid.noDataOutline(theme), lineWidth: 1)
                    .frame(width: 10, height: 10)
                Text("No data")
            }
            Spacer(minLength: 0)
        }
        .font(Typography.micro)
        .foregroundStyle(theme.secondaryText)
        .accessibilityHidden(true)
    }

    private func item(_ fill: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(fill)
                .frame(width: 10, height: 10)
            Text(title)
        }
    }
}

/// A week-per-column grid, oldest on the left. Days that met the goal are
/// full colour; days that missed it are shaded by how close they came;
/// outlined days have no data.
struct StreakGrid: View {
    let weeks: Int
    let today: DayKey
    let steps: [DayKey: Double]
    let goalForDay: (DayKey) -> Int
    var graceDay: DayKey? = nil

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    private let calendar = Calendar.current

    enum CellState: Equatable {
        case met
        case grace
        /// How far towards the goal, 0 to 1.
        case missed(Double)
        case noData, future
    }

    var body: some View {
        let start = Period.containing(today, kind: .week, calendar: calendar).days.lowerBound
            .adding(days: -7 * (weeks - 1), calendar: calendar)
        let metDays = (0..<(weeks * 7)).filter { [.met, .grace].contains(state(start.adding(days: $0, calendar: calendar))) }.count
        HStack(spacing: 5) {
            ForEach(0..<weeks, id: \.self) { week in
                VStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { weekday in
                        let day = start.adding(days: week * 7 + weekday, calendar: calendar)
                        let cellState = state(day)
                        let cascade = Double(week) * 0.035 + Double(weekday) * 0.015
                        cell(for: cellState, isToday: day == today)
                            .scaleEffect(revealed || reduceMotion ? 1 : 0.3)
                            .opacity(revealed ? 1 : 0)
                            .animation(
                                reduceMotion ? .easeOut(duration: 0.2) : Motion.pop.delay(0.3 + cascade),
                                value: revealed
                            )
                            // Steps that load after the grid is up colour in
                            // with the same sweep, oldest week first.
                            .animation(
                                reduceMotion ? .easeOut(duration: 0.2) : Motion.settle.delay(cascade),
                                value: cellState
                            )
                    }
                }
            }
        }
        .onAppear { revealed = true }
        .accessibilityElement()
        .accessibilityLabel("Last \(weeks) weeks")
        .accessibilityValue("Goal met on \(metDays) days")
    }

    private func state(_ day: DayKey) -> CellState {
        if day > today { return .future }
        if day == graceDay { return .grace }
        guard let value = steps[day] else { return .noData }
        let progress = GoalProgress(value: value, goal: Double(goalForDay(day)))
        return progress.isComplete ? .met : .missed(progress.fraction)
    }

    /// Faint, but still visible on dark glass, where the hairline colour isn't.
    static func noDataOutline(_ theme: Theme) -> Color {
        theme.tertiaryText.opacity(0.5)
    }

    static func shade(for state: CellState, theme: Theme) -> Color {
        switch state {
        case .met: theme.activity
        case .grace: theme.highlight
        case .missed(let fraction): theme.activity.opacity(0.12 + 0.4 * min(max(fraction, 0), 1))
        case .noData, .future: .clear
        }
    }

    @ViewBuilder
    private func cell(for state: CellState, isToday: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        Group {
            switch state {
            case .met, .grace, .missed:
                shape.fill(Self.shade(for: state, theme: theme))
            case .noData:
                shape.strokeBorder(Self.noDataOutline(theme), lineWidth: 1)
            case .future:
                Color.clear
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay {
            if isToday {
                shape.strokeBorder(theme.primaryText.opacity(0.7), lineWidth: 1.5)
            }
        }
    }
}
