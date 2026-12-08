import SwiftUI
import Charts
import ProjectGoKit

/// The home screen: three scores up top, a plain-language read of the day,
/// then cards for activity, water, vitals and the next walk.
struct TodayView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.todayPath) {
            ScrollView {
                VStack(spacing: Space.s) {
                    header
                    if activity.access == .notDetermined {
                        HealthPrompt()
                    } else {
                        rings
                            .padding(.vertical, Space.s)
                        BriefCard()
                        GroupLabel(title: "Activity")
                        StepsCard()
                        HStack(alignment: .top, spacing: Space.s) {
                            WaterCard()
                            EnergyCard()
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        GroupLabel(title: "Body")
                        VitalsGrid()
                        WalkCard()
                    }
                }
                .padding(.horizontal, Space.m)
                .padding(.bottom, Space.xl)
            }
            .scrollIndicators(.hidden)
            .background { AmbientBackdrop(tints: [theme.sleep, theme.recovery, theme.strain]) }
            .refreshable { await refreshAll() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .score(let kind): ScoreDetailView(kind: kind)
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
    }

    private var streak: StreakSummary {
        StreakCalculator.summarise(
            completedDays: StreakCalculator.completedDays(values: activity.dailySteps, goals: preferences.snapshot.stepGoals),
            today: activity.today
        )
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .textCase(.uppercase)
                Text("Today")
                    .font(Typography.screenTitle)
                    .foregroundStyle(theme.primaryText)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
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
        let today = scores.todayScores
        return HStack(spacing: Space.xs) {
            ringLink(.sleep, value: today.sleep?.value, caption: ScoreCopy.sleepCaption(today.sleep?.value))
            ringLink(.recovery, value: today.recovery?.value, caption: ScoreCopy.recoveryCaption(scores.recoveryState))
            ringLink(.strain, value: today.strain?.value, caption: ScoreCopy.strainCaption(today.strain?.value))
        }
    }

    private func ringLink(_ kind: ScoreKind, value: Int?, caption: String) -> some View {
        NavigationLink(value: TodayRoute.score(kind)) {
            LabelledScoreRing(kind: kind, value: value, caption: caption)
        }
        .buttonStyle(CardButtonStyle())
    }
}

/// The plain-language read of the day, with a way into the coach.
private struct BriefCard: View {
    @Environment(ScoresStore.self) private var scores
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme

    var body: some View {
        let recovery: Int? = scores.todayScores.recovery?.value
        let learning: Int = if case .learning(let days) = scores.recoveryState { days } else { 0 }
        let copy = ScoreCopy.brief(scores.brief, recovery: recovery, learningDays: learning)
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                Text(copy.title)
                    .font(.system(.headline, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                Text(copy.body)
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    router.tab = .coach
                } label: {
                    HStack(spacing: Space.xs) {
                        Image(systemName: "sparkles")
                        Text("Ask your coach")
                        Spacer()
                        DisclosureMark()
                    }
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, Space.m)
                    .frame(minHeight: 44)
                    .glassSurface(in: Capsule(), tint: theme.recovery.opacity(0.25), interactive: true, fallback: theme.cardRaised)
                }
                .buttonStyle(CardButtonStyle())
                .padding(.top, Space.xxs)
            }
        }
    }
}

private struct StepsCard: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme

    var body: some View {
        let progress = GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal()))
        let unit = preferences.snapshot.distanceUnit
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Steps", symbol: "figure.walk", tint: theme.activity) {
                    Text("\(progress.percent)%")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold).monospacedDigit())
                        .foregroundStyle(progress.isComplete ? theme.activity : theme.secondaryText)
                }
                HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                    Text((activity.todaySteps ?? 0).formatted(.number.precision(.fractionLength(0))))
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold).monospacedDigit())
                        .foregroundStyle(theme.primaryText)
                        .contentTransition(.numericText(value: activity.todaySteps ?? 0))
                    Text("of \(preferences.stepGoal().formatted())")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                    Spacer()
                    if let metres = activity.todayDistanceMetres {
                        Text("\(unit.fromMetres(metres).formatted(.number.precision(.fractionLength(1)))) \(unit.symbol)")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                .accessibilityElement(children: .combine)
                ProgressCapsule(fraction: progress.fraction, tint: theme.activity)
                StepsByHourChart(hourly: activity.hourlySteps)
                    .frame(height: 84)
                    .padding(.top, Space.xs)
                if case .failed(let message) = activity.state {
                    Text(message).font(Typography.caption).foregroundStyle(theme.warning)
                }
            }
        }
    }
}

/// Today's steps by hour. Starts at the first hour with steps (or 6 AM), so
/// the night doesn't take up half the chart.
struct StepsByHourChart: View {
    let hourly: [Date: Double]
    @Environment(\.theme) private var theme

    var body: some View {
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: .now)
        let sixAM = calendar.date(byAdding: .hour, value: 6, to: midnight) ?? midnight
        let firstHour = hourly.filter { $0.value > 0 }.keys.min() ?? sixAM
        let start = min(firstHour, sixAM)
        let end = calendar.date(byAdding: .day, value: 1, to: midnight) ?? midnight
        let currentHour = calendar.dateInterval(of: .hour, for: .now)?.start
        Chart {
            ForEach(hourly.sorted(by: { $0.key < $1.key }), id: \.key) { hour, steps in
                BarMark(x: .value("Hour", hour, unit: .hour), y: .value("Steps", steps))
                    .foregroundStyle(hour == currentHour ? theme.activity : theme.activity.opacity(0.4))
                    .cornerRadius(3)
            }
        }
        .chartXScale(domain: start...end)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisValueLabel(format: .dateTime.hour())
                    .foregroundStyle(theme.tertiaryText)
            }
        }
        .chartYAxis(.hidden)
        .accessibilityLabel("Steps by hour today")
        .overlay {
            if hourly.isEmpty {
                Text("Your walking shows up here as the day goes on.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }
}

private struct WaterCard: View {
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme

    var body: some View {
        let unit = preferences.snapshot.volumeUnit
        let progress = GoalProgress(value: hydration.total(on: DayKey(.now)), goal: preferences.waterGoal())
        let serving = unit.defaultServingsInMillilitres[1]
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                NavigationLink(value: TodayRoute.water) {
                    VStack(alignment: .leading, spacing: Space.s) {
                        CardTitle(title: "Water", symbol: "drop.fill", tint: theme.hydration) { DisclosureMark() }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(VolumeFormat.short(progress.value, unit))
                                .font(Typography.metric)
                                .foregroundStyle(theme.primaryText)
                                .contentTransition(.numericText(value: progress.value))
                            Text("of \(VolumeFormat.short(progress.goal, unit))")
                                .font(Typography.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                        ProgressCapsule(fraction: progress.fraction, tint: theme.hydration)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(CardButtonStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens water")
                Spacer(minLength: 0)
                Button {
                    hydration.log(millilitres: serving)
                    Haptics.commit()
                } label: {
                    Label(VolumeFormat.short(serving, unit), systemImage: "plus")
                        .font(.system(.subheadline, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(theme.primaryText)
                        .glassSurface(in: Capsule(), tint: theme.hydration.opacity(0.45), interactive: true, fallback: theme.hydration.opacity(0.14))
                }
                .buttonStyle(CardButtonStyle())
                .accessibilityLabel("Log \(VolumeFormat.spoken(serving, unit)) of water")
            }
        }
    }
}

private struct EnergyCard: View {
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Active energy", symbol: "flame", tint: theme.strain)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(activity.todayEnergy.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "–")
                            .font(Typography.metric)
                            .foregroundStyle(theme.primaryText)
                        if activity.todayEnergy != nil {
                            Text("kcal").font(Typography.caption).foregroundStyle(theme.secondaryText)
                        }
                    }
                    Text(activity.todayFlights.map { "\(Int($0)) floors climbed" } ?? "No floors yet")
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                Spacer(minLength: 0)
                ZoneStrip(minutes: scores.todayScores.strain?.zoneMinutes)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Five small bars for time in each heart rate zone.
struct ZoneStrip: View {
    let minutes: [Double]?
    @Environment(\.theme) private var theme

    var body: some View {
        let values = minutes ?? Array(repeating: 0, count: 5)
        let peak = max(values.max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(values.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(values[index] > 0 ? theme.strain.opacity(0.35 + 0.13 * Double(index)) : theme.rule)
                        .frame(height: max(4, 28 * values[index] / peak))
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 28, alignment: .bottom)
            Text(minutes == nil ? "Heart zones need a Watch" : "Heart zones today")
                .font(Typography.micro)
                .foregroundStyle(theme.tertiaryText)
        }
        .accessibilityLabel("Minutes in heart rate zones")
        .accessibilityValue(values.enumerated().map { "zone \($0.offset + 1), \(Int($0.element)) minutes" }.joined(separator: ", "))
    }
}

private struct VitalsGrid: View {
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        let today = scores.todayScores
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)], spacing: Space.s) {
            VitalTile(
                title: "HRV", symbol: "waveform.path.ecg", tint: theme.recovery,
                value: today.hrv.map { "\(Int($0.rounded()))" }, unit: "ms",
                note: compare(today.hrv, scores.hrvBaseline, higherIsBetter: true, unit: "ms")
            )
            VitalTile(
                title: "Resting heart rate", symbol: "heart.fill", tint: theme.strain,
                value: today.restingHeartRate.map { "\(Int($0.rounded()))" }, unit: "bpm",
                note: compare(today.restingHeartRate, scores.restingBaseline, higherIsBetter: false, unit: "bpm")
            )
            VitalTile(
                title: "Time asleep", symbol: "bed.double.fill", tint: theme.sleep,
                value: today.night.map { ScoreCopy.duration($0.asleep) }, unit: nil,
                note: today.night?.bedtime.map { "Fell asleep \($0.formatted(date: .omitted, time: .shortened))" }
            )
            VitalTile(
                title: "Sleep efficiency", symbol: "percent", tint: theme.sleep,
                value: today.night?.efficiency.map { "\(Int(($0 * 100).rounded()))" }, unit: "%",
                note: today.night.map { "Awake \(ScoreCopy.duration($0.awake))" }
            )
        }
    }

    private func compare(_ value: Double?, _ baseline: Double?, higherIsBetter: Bool, unit: String) -> String? {
        guard let value, let baseline else { return nil }
        let delta = Int((value - baseline).rounded())
        if delta == 0 { return "Same as usual" }
        return "\(delta > 0 ? "+" : "")\(delta) \(unit) vs usual"
    }
}

struct VitalTile: View {
    let title: String
    let symbol: String
    let tint: Color
    let value: String?
    let unit: String?
    let note: String?
    @Environment(\.theme) private var theme

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.xs) {
                CardTitle(title: title, symbol: symbol, tint: tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value ?? "–")
                        .font(Typography.metric)
                        .foregroundStyle(theme.primaryText)
                    if let unit, value != nil {
                        Text(unit).font(Typography.caption).foregroundStyle(theme.secondaryText)
                    }
                }
                Text(note ?? "No data yet")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WalkCard: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(PlanStore.self) private var plans
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.theme) private var theme

    var body: some View {
        let progress = GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal()))
        let remaining = Int(progress.remaining)
        let next = WalkWindowRecommender.recommend(
            conditions.request(remainingSteps: remaining, preferredHours: preferences.snapshot.preferredWalkingHours)
        ).first
        NavigationLink(value: TodayRoute.plan) {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    CardTitle(title: plans.current == nil ? "Next walk" : "Walking plan", symbol: "map.fill", tint: theme.activity) { DisclosureMark() }
                    if let next {
                        Text("\(next.start.formatted(date: .omitted, time: .shortened)), about \(next.minutes) min")
                            .font(Typography.metricSmall)
                            .foregroundStyle(theme.primaryText)
                        Text(next.reason == .fitsGoal
                             ? "Covers the \(remaining.formatted()) steps left at a steady pace."
                             : "\(next.reason.explanation(temperature: next.temperatureCelsius)). Covers the \(remaining.formatted()) steps left.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                            .multilineTextAlignment(.leading)
                    } else {
                        Text(remaining == 0 ? "Step goal done for today." : "No time left in your walking hours today.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
            }
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your walking plan")
    }
}

private struct HealthPrompt: View {
    @Environment(ActivityStore.self) private var activity
    @Environment(Preferences.self) private var preferences
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: Space.xs) {
                    ForEach(ScoreKind.allCases) { kind in
                        Image(systemName: kind.symbol).foregroundStyle(kind.tint(theme))
                    }
                }
                .font(.title3)
                .accessibilityHidden(true)
                Text("Connect Apple Health")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Text("Steps, sleep and heart data come from Apple Health. Your scores are worked out on this iPhone and stay here.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                Button("Allow access") {
                    Task {
                        await activity.requestAccess()
                        await scores.refresh(sleepNeed: preferences.snapshot.sleepNeedHours * 3_600, birthYear: preferences.snapshot.birthYear)
                    }
                }
                .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
            }
        }
        .padding(.top, Space.l)
    }
}
