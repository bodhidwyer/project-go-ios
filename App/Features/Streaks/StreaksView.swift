import SwiftUI
import ProjectGoKit

/// Step-goal streaks: where the current one stands, the last twelve weeks at
/// a glance, and every run of two days or more.
struct StreaksView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 88

    private let calendar = Calendar.current

    var body: some View {
        let summary = self.summary
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                hero(summary)
                StreakGrid(
                    weeks: 12,
                    today: activity.today,
                    steps: activity.dailySteps,
                    goals: preferences.snapshot.stepGoals
                )
                .padding(.vertical, Space.s)
                history(summary)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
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
    }

    private var summary: StreakSummary {
        StreakCalculator.summarise(
            completedDays: StreakCalculator.completedDays(values: activity.dailySteps, goals: preferences.snapshot.stepGoals),
            today: activity.today,
            calendar: calendar
        )
    }

    private func hero(_ summary: StreakSummary) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text(summary.current.formatted())
                    .font(Typography.hero(heroSize))
                    .foregroundStyle(summary.current > 0 ? theme.highlight : theme.canvasText)
                Text(summary.current == 1 ? "day" : "days")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Current streak, \(summary.current) days")

            Text(statusLine(summary))
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)

            Text(summary.longest > 0 ? "Longest: \(summary.longest) days" : "Longest: –")
                .font(Typography.label.weight(.semibold))
                .foregroundStyle(theme.canvasText)
        }
        .padding(.top, Space.m)
    }

    private func statusLine(_ summary: StreakSummary) -> String {
        let remaining = max(0, preferences.stepGoal() - Int(activity.todaySteps ?? 0))
        if summary.isAtRiskToday {
            return "\(remaining.formatted()) more steps today keeps it going."
        }
        if summary.current > 0 {
            return "Today's goal is done. Come back tomorrow to make it \(summary.current + 1)."
        }
        if remaining == 0 {
            return "Goal reached today."
        }
        return "Hit today's goal of \(preferences.stepGoal().formatted()) steps to start a streak."
    }

    @ViewBuilder
    private func history(_ summary: StreakSummary) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "History")
            if summary.history.isEmpty {
                Text("Streaks of two days or more will be listed here.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            } else {
                ForEach(summary.history, id: \.start) { run in
                    HStack(alignment: .firstTextBaseline) {
                        Text(runDates(run))
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                        Spacer()
                        Text("\(run.length) days")
                            .font(Typography.metric)
                            .foregroundStyle(run.length == summary.longest ? theme.sheetHighlight : theme.primaryText)
                    }
                    .accessibilityElement(children: .combine)
                    if run.start != summary.history.last?.start {
                        Divider().overlay(theme.sheetRule)
                    }
                }
            }
        }
        .padding(Space.page)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.sheet, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
    }

    private func runDates(_ run: StreakRun) -> String {
        let start = run.start.startDate(in: calendar)
        let end = run.end.startDate(in: calendar)
        return (start..<end.addingTimeInterval(1)).formatted(.interval.day().month(.abbreviated).year())
    }
}

/// A week-per-column grid. Filled squares met the goal, dim squares have data
/// but missed it, outlined squares have no data. Columns run left to right
/// into the current week.
struct StreakGrid: View {
    let weeks: Int
    let today: DayKey
    let steps: [DayKey: Double]
    let goals: GoalHistory

    @Environment(\.theme) private var theme
    private let calendar = Calendar.current

    var body: some View {
        let start = Period.containing(today, kind: .week, calendar: calendar).days.lowerBound
            .adding(days: -7 * (weeks - 1), calendar: calendar)
        let metDays = (0..<(weeks * 7)).filter { state(start.adding(days: $0, calendar: calendar)) == .met }.count
        HStack(spacing: 4) {
            ForEach(0..<weeks, id: \.self) { week in
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { weekday in
                        let day = start.adding(days: week * 7 + weekday, calendar: calendar)
                        cell(for: state(day))
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Last \(weeks) weeks")
        .accessibilityValue("Goal met on \(metDays) days")
    }

    enum CellState { case met, missed, noData, future }

    private func state(_ day: DayKey) -> CellState {
        if day > today { return .future }
        guard let value = steps[day] else { return .noData }
        return GoalProgress(value: value, goal: goals.goal(on: day)).isComplete ? .met : .missed
    }

    @ViewBuilder
    private func cell(for state: CellState) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        switch state {
        case .met: shape.fill(theme.activity).aspectRatio(1, contentMode: .fit)
        case .missed: shape.fill(theme.activity.opacity(0.22)).aspectRatio(1, contentMode: .fit)
        case .noData: shape.strokeBorder(theme.rule, lineWidth: 1).aspectRatio(1, contentMode: .fit)
        case .future: Color.clear.aspectRatio(1, contentMode: .fit)
        }
    }
}
