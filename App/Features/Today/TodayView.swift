import SwiftUI
import Charts
import ProjectGoKit

/// The home screen. One number leads (today's steps); everything else is
/// supporting detail on the sheet below.
struct TodayView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 76

    var body: some View {
        NavigationStack {
            content
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, Space.page)
                    .padding(.top, Space.s)
                if activity.access == .notDetermined {
                    HealthPrompt()
                        .padding(Space.page)
                } else {
                    hero
                        .padding(.horizontal, Space.page)
                        .padding(.top, Space.l)
                    HourlyStepsChart(hourly: activity.hourlySteps)
                        .frame(height: 112)
                        .padding(.horizontal, Space.page)
                        .padding(.vertical, Space.l)
                }
                sheet
            }
        }
        .scrollIndicators(.hidden)
        .background(theme.canvas.ignoresSafeArea())
        .refreshable { await activity.refresh() }
    }

    private var stepProgress: GoalProgress {
        GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal()))
    }

    private var streak: StreakSummary {
        StreakCalculator.summarise(
            completedDays: StreakCalculator.completedDays(values: activity.dailySteps, goals: preferences.snapshot.stepGoals),
            today: activity.today
        )
    }

    private var header: some View {
        HStack {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.abbreviated))
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)
            Spacer()
            NavigationLink {
                StreaksView()
            } label: {
                Label(streak.current > 0 ? "\(streak.current)-day streak" : "Streak", systemImage: "flame.fill")
                    .font(Typography.caption)
                    .foregroundStyle(streak.current > 0 && !streak.isAtRiskToday ? theme.highlight : theme.canvasSecondaryText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(streak.isAtRiskToday
                ? "\(streak.current) day streak, reach today's goal to keep it"
                : "\(streak.current) day streak")
            .accessibilityHint("Shows your streak history")
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text((activity.todaySteps ?? 0).formatted(.number.precision(.fractionLength(0))))
                    .font(Typography.hero(heroSize))
                    .foregroundStyle(theme.canvasText)
                    .contentTransition(.numericText(value: activity.todaySteps ?? 0))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("/ \(preferences.stepGoal().formatted())")
                    .font(Typography.label)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(Int(activity.todaySteps ?? 0)) steps of \(preferences.stepGoal())")

            TrackBar(fraction: stepProgress.fraction, tint: theme.activity, track: theme.rule)

            Text(progressLine)
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)
        }
    }

    private var progressLine: String {
        if case .failed(let message) = activity.state { return message }
        if stepProgress.isComplete { return "Goal reached. \(stepProgress.percent)% of today's target." }
        return "\(stepProgress.percent)% of today's goal · \(Int(stepProgress.remaining).formatted()) to go"
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack(spacing: 0) {
                let unit = preferences.snapshot.distanceUnit
                Metric(
                    value: activity.todayDistanceMetres.map { unit.fromMetres($0).formatted(.number.precision(.fractionLength(2))) },
                    unit: unit.symbol, label: "Distance"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                Metric(
                    value: activity.todayEnergy.map { $0.formatted(.number.precision(.fractionLength(0))) },
                    unit: "kcal", label: "Active energy"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                Metric(
                    value: activity.todayFlights.map { $0.formatted(.number.precision(.fractionLength(0))) },
                    unit: nil, label: "Floors"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider().overlay(theme.sheetRule)
            WaterStrip()
            Divider().overlay(theme.sheetRule)
            WalkSuggestionRow(remainingSteps: Int(stepProgress.remaining))
        }
        .padding(Space.page)
        .padding(.bottom, Space.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet)
                .fill(theme.sheet)
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

/// Today's steps by hour. The current hour is drawn in the accent; earlier
/// hours are muted so the shape of the day reads at a glance.
struct HourlyStepsChart: View {
    let hourly: [Date: Double]
    @Environment(\.theme) private var theme

    var body: some View {
        let currentHour = Calendar.current.dateInterval(of: .hour, for: .now)?.start
        Chart {
            ForEach(hourly.sorted(by: { $0.key < $1.key }), id: \.key) { hour, steps in
                BarMark(x: .value("Hour", hour, unit: .hour), y: .value("Steps", steps))
                    .foregroundStyle(hour == currentHour ? theme.activity : theme.activity.opacity(0.45))
                    .cornerRadius(4)
            }
        }
        .chartXScale(domain: Calendar.current.startOfDay(for: .now)...Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now))!)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisValueLabel(format: .dateTime.hour())
                    .foregroundStyle(theme.canvasSecondaryText)
            }
        }
        .chartYAxis(.hidden)
        .accessibilityLabel("Steps by hour today")
        .overlay {
            if hourly.isEmpty {
                Text("Your day's walking will show up here.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
        }
    }
}

private struct HealthPrompt: View {
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Steps come from Apple Health")
                .font(Typography.sectionTitle)
                .foregroundStyle(theme.canvasText)
            Text("Your iPhone already counts steps. Allow access and they'll appear here. Everything stays on your device.")
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)
            Button("Connect Apple Health") {
                Task { await activity.requestAccess() }
            }
            .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
        }
    }
}

private struct WaterStrip: View {
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme

    var body: some View {
        let today = DayKey(.now)
        let unit = preferences.snapshot.volumeUnit
        let progress = GoalProgress(value: hydration.total(on: today), goal: preferences.waterGoal())
        let quickAdd = unit.defaultServingsInMillilitres[1]
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Water").font(Typography.caption).foregroundStyle(theme.secondaryText)
                    Text("\(VolumeFormat.short(progress.value, unit)) of \(VolumeFormat.short(progress.goal, unit))")
                        .font(Typography.metric)
                        .foregroundStyle(theme.primaryText)
                        .contentTransition(.numericText(value: progress.value))
                }
                Spacer()
                Button {
                    hydration.log(millilitres: quickAdd)
                    Haptics.commit()
                } label: {
                    Label(VolumeFormat.short(quickAdd, unit), systemImage: "plus")
                }
                .buttonStyle(ChipButtonStyle(tint: theme.sheetHydration, label: theme.sheetOnAccent))
                .accessibilityLabel("Log \(VolumeFormat.spoken(quickAdd, unit)) of water")
            }
            TrackBar(fraction: progress.fraction, tint: theme.sheetHydration, track: theme.sheetRule, segments: 16, height: 8)
        }
    }
}

private struct WalkSuggestionRow: View {
    let remainingSteps: Int
    @Environment(\.theme) private var theme
    @Environment(Preferences.self) private var preferences
    @Environment(WalkConditionsStore.self) private var conditions

    var body: some View {
        let windows = WalkWindowRecommender.recommend(
            conditions.request(remainingSteps: remainingSteps, preferredHours: preferences.snapshot.preferredWalkingHours)
        )
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Next walk").font(Typography.caption).foregroundStyle(theme.secondaryText)
            if let next = windows.first {
                Text("\(next.start.formatted(date: .omitted, time: .shortened)) · about \(next.minutes) min")
                    .font(Typography.metric)
                    .foregroundStyle(theme.primaryText)
                Text(next.reason == .fitsGoal
                     ? "Covers the \(remainingSteps.formatted()) steps left at a steady pace."
                     : "\(next.reason.explanation(temperature: next.temperatureCelsius)). Covers the \(remainingSteps.formatted()) steps left.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            } else if remainingSteps == 0 {
                Text("You're done for today.")
                    .font(Typography.metric)
                    .foregroundStyle(theme.primaryText)
            } else {
                Text("No time left in your walking hours today.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
