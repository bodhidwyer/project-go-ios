import SwiftUI
import Charts
import ProjectGoKit

/// The plain-language read of the day, the strain to aim for, and a way
/// into the coach.
/// Apple Intelligence's read of the day, under the plain brief. It only
/// reads today's numbers with the person's OK, which is the same switch the
/// coach uses, and only on iPhones that can run the model.
private struct AIDayRead: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        if OnDeviceAI.isReady {
            if preferences.snapshot.coachSharesHealthSummary {
                AIWrittenText(
                    task: "In two or three sentences, read the person's day so far: how they slept and recovered, what that means for how hard to push today, and one specific thing to do next. Address them as you.",
                    prompt: HealthSummary.today(preferences: preferences, activity: activity, hydration: hydration, scores: scores, includeTime: false)
                )
                .padding(.top, Space.xxs)
            } else {
                Button {
                    Haptics.tick()
                    preferences.update { $0.coachSharesHealthSummary = true }
                } label: {
                    Label("Let Apple Intelligence read today's numbers on this iPhone", systemImage: "apple.intelligence")
                        .font(.app(.footnote, weight: .semibold))
                        .foregroundStyle(theme.secondaryText)
                        .multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct BriefCard: View {
    @Environment(ScoresStore.self) private var scores
    @Environment(ActivityStore.self) private var activity
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pending = scores.isFirstLoadPending(access: activity.access)
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                // Until the first scores land, a placeholder holds the
                // card's shape. Showing the no-Watch copy for that second
                // would tell Watch wearers something untrue.
                if pending {
                    placeholder
                        .transition(.opacity)
                } else {
                    brief
                        .transition(.opacity)
                    AIDayRead()
                }
                Button {
                    router.tab = .coach
                } label: {
                    HStack(spacing: Space.xs) {
                        Image(systemName: "sparkles")
                        Text("Ask your coach")
                        Spacer()
                        DisclosureMark()
                    }
                    .font(.app(.subheadline, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, Space.m)
                    .frame(minHeight: 44)
                    .glassSurface(in: Capsule(), tint: theme.recovery.opacity(0.25), interactive: true, fallback: theme.cardRaised)
                }
                .buttonStyle(CardButtonStyle())
                .padding(.top, Space.xxs)
            }
        }
        .animation(Motion.resolve(Motion.settle, reduceMotion), value: pending)
    }

    private var brief: some View {
        let recovery: Int? = scores.todayScores.recovery?.value
        let learning: Int = if case .learning(let days) = scores.recoveryState { days } else { 0 }
        let copy = ScoreCopy.brief(scores.brief, recovery: recovery, learningDays: learning)
        let tint = ScoreCopy.briefTint(scores.brief, theme: theme)
        return VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.xs) {
                Image(systemName: ScoreCopy.briefSymbol(scores.brief))
                    .font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 30, height: 30)
                    .background(tint.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
                Text(copy.title)
                    .font(.app(.headline, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
            }
            Text(copy.body)
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if let recovery {
                StrainTargetBar(target: DailyBrief.targetStrain(recovery: recovery), current: scores.todayScores.strain?.value)
                    .padding(.vertical, Space.xxs)
            }
        }
    }

    /// Grey bars in the shape of a brief, for the moment before scores load.
    private var placeholder: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.xs) {
                Circle()
                    .fill(theme.secondaryText.opacity(0.16))
                    .frame(width: 30, height: 30)
                Text("Reading last night")
                    .font(.app(.headline, weight: .semibold))
            }
            Text("Sleep, recovery and strain are being worked out from Apple Health on this iPhone.")
                .font(Typography.label)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(theme.secondaryText)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Working out today's scores")
    }
}

/// A configurable daily intention with one action for the selected goal.
struct DailyFocusCard: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(PlanStore.self) private var plans
    @Environment(TabRouter.self) private var router
    @Environment(\.theme) private var theme

    private var today: DayKey { activity.today }
    private var focus: DailyFocus { preferences.snapshot.dailyFocus }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Today's focus", symbol: symbol, tint: tint)
                Text(detail)
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: act) {
                    HStack {
                        Text(actionTitle)
                        Spacer()
                        Image(systemName: "arrow.right")
                    }
                    .font(Typography.cardTitle)
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, Space.m)
                    .frame(minHeight: 44)
                    .glassSurface(in: Capsule(), interactive: true, fallback: theme.cardRaised)
                }
                .buttonStyle(CardButtonStyle())
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var symbol: String {
        switch focus {
        case .steps: "figure.walk"
        case .water: "drop.fill"
        case .walk: "map.fill"
        }
    }

    private var tint: Color {
        switch focus {
        case .steps: theme.activity
        case .water: theme.hydration
        case .walk: theme.recovery
        }
    }

    private var detail: String {
        switch focus {
        case .steps:
            let goal = preferences.stepGoal(on: today)
            // No count yet means unknown, not zero.
            guard let todaySteps = activity.todaySteps else {
                return "Today's goal is \(goal.formatted()) steps. Your count shows up once Apple Health has it."
            }
            let steps = Int(todaySteps)
            guard steps < goal else { return "\(steps.formatted()) of \(goal.formatted()) steps. Goal done." }
            return "\(steps.formatted()) of \(goal.formatted()) steps. \((goal - steps).formatted()) to go."
        case .water:
            let goal = preferences.waterGoal(on: today)
            let total = hydration.total(on: today)
            let unit = preferences.snapshot.volumeUnit
            guard total < goal else { return "\(VolumeFormat.short(total, unit)) of \(VolumeFormat.short(goal, unit)). Goal done." }
            return "\(VolumeFormat.short(total, unit)) of \(VolumeFormat.short(goal, unit)). \(VolumeFormat.short(goal - total, unit)) to go."
        case .walk:
            let target = plans.stepTarget(on: today, goal: preferences.stepGoal(on: today))
            guard let todaySteps = activity.todaySteps else {
                return "A comfortable walk counts toward today's \(target.formatted())-step target."
            }
            let remaining = max(0, target - Int(todaySteps))
            return remaining == 0 ? "Today's step target is done. Take a recovery walk if it feels good." : "A comfortable walk can add to the \(remaining.formatted()) steps left today."
        }
    }

    private var actionTitle: String {
        switch focus {
        case .steps: "Open step trends"
        case .water: "Log 250 ml"
        case .walk: "Open walking plan"
        }
    }

    private func act() {
        Haptics.tick()
        switch focus {
        case .steps:
            router.tab = .trends
        case .water:
            hydration.log(millilitres: 250)
        case .walk:
            router.todayPath.append(.plan)
        }
    }
}

/// Today's strain so far against the range today's recovery suggests.
struct StrainTargetBar: View {
    let target: ClosedRange<Int>
    let current: Int?
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Strain target")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                Spacer()
                Text("\(current.map { "\($0)%" } ?? "–") of \(target.lowerBound) to \(target.upperBound)%")
                    .font(.app(.caption, weight: .semibold).monospacedDigit())
                    .foregroundStyle(theme.primaryText)
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.strain.opacity(0.14))
                    Capsule()
                        .fill(theme.strain.opacity(0.45))
                        .frame(width: width * Double(target.upperBound - target.lowerBound) / 100)
                        .offset(x: width * Double(target.lowerBound) / 100)
                    if let current {
                        Circle()
                            .fill(theme.strain)
                            .overlay(Circle().stroke(theme.canvas, lineWidth: 2))
                            .frame(width: 14, height: 14)
                            .shadow(color: theme.strain.opacity(0.7), radius: 5)
                            .offset(x: min(max(width * Double(current) / 100 - 7, 0), width - 14))
                    }
                }
                .frame(height: 14)
            }
            .frame(height: 14)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Strain target")
        .accessibilityValue("\(current.map { "\($0) percent so far" } ?? "No strain yet"), target \(target.lowerBound) to \(target.upperBound) percent")
    }
}

struct StepsCard: View {
    let day: DayKey
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Goes up by one each time today's steps reach the goal on screen.
    @State private var celebrations = 0

    var body: some View {
        let goal = Double(preferences.stepGoal(on: day))
        let steps = activity.steps(on: day)
        let progress = GoalProgress(value: steps ?? 0, goal: goal)
        let detail = activity.detail(on: day)
        let unit = preferences.snapshot.distanceUnit
        let isToday = day == activity.today
        // "No steps recorded" would be untrue while the first load runs.
        let pending = activity.isFirstLoadPending
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Steps", symbol: "figure.walk", tint: theme.activity) {
                    HStack(spacing: 4) {
                        if progress.isComplete {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(theme.activity)
                                .transition(.scale(scale: 0.4).combined(with: .opacity))
                                .accessibilityHidden(true)
                        }
                        Text(steps == nil ? "–" : "\(progress.percent)%")
                            .font(.app(.subheadline, weight: .semibold).monospacedDigit())
                            .foregroundStyle(progress.isComplete ? theme.activity : theme.secondaryText)
                            .contentTransition(.numericText(value: Double(progress.percent)))
                            .animation(Motion.resolve(Motion.settle, reduceMotion), value: progress.percent)
                    }
                    .animation(Motion.resolve(Motion.pop, reduceMotion), value: progress.isComplete)
                }
                HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                    Text(steps.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "–")
                        .font(Typography.giant(48))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(theme.primaryText)
                        .contentTransition(.numericText(value: steps ?? 0))
                        .animation(Motion.resolve(Motion.settle, reduceMotion), value: steps)
                    Text("of \(Int(goal).formatted())")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                    Spacer()
                    if let metres = detail?.distanceMetres {
                        // Rolls with the step count when another day is picked.
                        Text("\(unit.fromMetres(metres).formatted(.number.precision(.fractionLength(1)))) \(unit.symbol)")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                            .contentTransition(.numericText(value: metres))
                            .animation(Motion.resolve(Motion.settle, reduceMotion), value: metres)
                    }
                }
                .accessibilityElement(children: .combine)
                StepsProgressChart(
                    day: day,
                    hourly: detail?.hourlySteps ?? [:],
                    goal: goal,
                    walkingHours: preferences.snapshot.preferredWalkingHours,
                    isToday: isToday
                )
                .frame(height: 128)
                .plotDrawsOn(delay: 0.45, duration: 1.0)
                .padding(.top, Space.xxs)
                Text(pending ? " " : paceNote(steps: steps, goal: goal, hourly: detail?.hourlySteps ?? [:], isToday: isToday))
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .contentTransition(.opacity)
                    .animation(Motion.resolve(Motion.settle, reduceMotion), value: pending)
                if isToday, case .failed(let message) = activity.state {
                    Text(message).font(Typography.caption).foregroundStyle(theme.warning)
                }
            }
        }
        .overlay { CelebrationBurst(trigger: celebrations, tint: theme.activity) }
        .overlay {
            CompletionPulse(count: celebrations, tint: theme.activity, shape: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        // Celebrate only when today's count crosses the goal while the card
        // is on screen, not when another day that met it is picked.
        .onChange(of: GoalCrossing(day: day, met: progress.isComplete)) { old, new in
            guard isToday, old.day == new.day, !old.met, new.met else { return }
            celebrations += 1
            Haptics.celebrate()
        }
    }

    private struct GoalCrossing: Equatable {
        let day: DayKey
        let met: Bool
    }

    private func paceNote(steps: Double?, goal: Double, hourly: [Date: Double], isToday: Bool) -> String {
        guard let steps else { return "No steps recorded on this day." }
        if steps >= goal {
            if let reached = DayProgress.goalReached(hourly: hourly, goal: goal, day: day) {
                return "Goal reached by \(min(reached, .now).formatted(date: .omitted, time: .shortened))."
            }
            return "Goal reached."
        }
        let short = Int((goal - steps).rounded())
        guard isToday else { return "Finished \(short.formatted()) steps short of the goal." }
        let pace = DayProgress.pace(at: .now, goal: goal, hours: preferences.snapshot.preferredWalkingHours, day: day)
        let gap = Int((steps - pace).rounded())
        if abs(gap) < 250 { return "Right on pace for your goal. The dotted line is a steady pace." }
        return gap > 0
            ? "\(gap.formatted()) steps ahead of a steady pace."
            : "\(abs(gap).formatted()) steps behind a steady pace. \(short.formatted()) to go."
    }
}

/// Steps adding up through the day, with the goal and a dotted line for the
/// steady pace that would reach it by the end of your walking hours.
struct StepsProgressChart: View {
    let day: DayKey
    let hourly: [Date: Double]
    let goal: Double
    let walkingHours: ClosedRange<Int>
    let isToday: Bool
    @Environment(\.theme) private var theme

    private struct Point: Identifiable {
        let date: Date
        let total: Double
        var id: Date { date }
    }

    var body: some View {
        let calendar = Calendar.current
        let interval = day.interval(in: calendar)
        let now = Date.now
        let line = DayProgress.cumulative(hourly: hourly, day: day, calendar: calendar)
            .map { Point(date: isToday ? min($0.date, now) : $0.date, total: $0.total) }
        let pace = paceLine(interval: interval, calendar: calendar)
        let top = max(goal, line.last?.total ?? 0) * 1.12
        Chart {
            ForEach(pace) { point in
                LineMark(x: .value("Time", point.date), y: .value("Steps", point.total), series: .value("Line", "Pace"))
                    .foregroundStyle(theme.tertiaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            }
            ForEach(line) { point in
                AreaMark(x: .value("Time", point.date), y: .value("Steps", point.total))
                    .foregroundStyle(LinearGradient(colors: [theme.activity.opacity(0.34), theme.activity.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Time", point.date), y: .value("Steps", point.total), series: .value("Line", "Steps"))
                    .foregroundStyle(theme.activity)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
            if isToday, line.count > 1, let last = line.last {
                PointMark(x: .value("Time", last.date), y: .value("Steps", last.total))
                    .foregroundStyle(theme.activity)
                    .symbolSize(55)
            }
            RuleMark(y: .value("Goal", goal))
                .foregroundStyle(theme.activity.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                .annotation(position: .top, alignment: .leading, spacing: 2) {
                    Text("Goal")
                        .font(Typography.micro)
                        .foregroundStyle(theme.tertiaryText)
                }
        }
        .chartXScale(domain: interval.start...interval.end)
        .chartYScale(domain: 0...top)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 6)) { _ in
                AxisValueLabel(format: .dateTime.hour())
                    .foregroundStyle(theme.tertiaryText)
            }
        }
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Steps through the day")
        .accessibilityValue("\(Int(line.last?.total ?? 0)) steps against a goal of \(Int(goal))")
        .overlay {
            if hourly.isEmpty {
                Text(isToday ? "Your steps build up here as the day goes on." : "No steps recorded.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
        }
    }

    private func paceLine(interval: DateInterval, calendar: Calendar) -> [Point] {
        guard let from = calendar.date(byAdding: .hour, value: walkingHours.lowerBound, to: interval.start),
              let to = calendar.date(byAdding: .hour, value: walkingHours.upperBound, to: interval.start),
              from > interval.start, to > from, to < interval.end else { return [] }
        return [
            Point(date: interval.start, total: 0),
            Point(date: from, total: 0),
            Point(date: to, total: goal),
            Point(date: interval.end, total: goal),
        ]
    }
}

struct WaterCard: View {
    let day: DayKey
    /// Today passes its namespace so the card zooms open into Water.
    var zoom: Namespace.ID? = nil
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Goes up by one each time a tap here reaches the goal.
    @State private var celebrations = 0

    var body: some View {
        let unit = preferences.snapshot.volumeUnit
        let progress = GoalProgress(value: hydration.total(on: day), goal: preferences.waterGoal(on: day))
        let serving = unit.defaultServingsInMillilitres[1]
        let isToday = day == DayKey(.now)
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
                if isToday {
                    Button {
                        let reachesGoal = !progress.isComplete && progress.value + serving >= progress.goal
                        withAnimation(Motion.resolve(Motion.settle, reduceMotion)) {
                            hydration.log(millilitres: serving)
                        }
                        if reachesGoal {
                            celebrations += 1
                            Haptics.celebrate()
                        } else {
                            Haptics.commit()
                        }
                    } label: {
                        Label(VolumeFormat.short(serving, unit), systemImage: "plus")
                            .font(.app(.subheadline, weight: .semibold))
                            .symbolEffect(.bounce, value: progress.value)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .foregroundStyle(theme.primaryText)
                            .glassSurface(in: Capsule(), tint: theme.hydration.opacity(0.45), interactive: true, fallback: theme.hydration.opacity(0.14))
                    }
                    .buttonStyle(CardButtonStyle())
                    .accessibilityLabel("Log \(VolumeFormat.spoken(serving, unit)) of water")
                } else {
                    let count = hydration.entries(on: day).count
                    Text(count == 0 ? "Nothing logged" : count == 1 ? "1 drink logged" : "\(count) drinks logged")
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .zoomSource(TodayRoute.water, in: zoom)
        .overlay {
            CompletionPulse(count: celebrations, tint: theme.hydration, shape: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .overlay { CelebrationBurst(trigger: celebrations, tint: theme.hydration, count: 14, reach: 40...90) }
    }
}

struct EnergyCard: View {
    let day: DayKey
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let detail = activity.detail(on: day)
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "Active energy", symbol: "flame", tint: theme.strain)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(detail?.energy.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "–")
                            .font(Typography.metric)
                            .foregroundStyle(theme.primaryText)
                            .contentTransition(.numericText(value: detail?.energy ?? 0))
                            .animation(Motion.resolve(Motion.settle, reduceMotion), value: detail?.energy)
                        if detail?.energy != nil {
                            Text("kcal").font(Typography.caption).foregroundStyle(theme.secondaryText)
                        }
                    }
                    Text(floorsLine(detail))
                        .font(Typography.caption)
                        .foregroundStyle(theme.secondaryText)
                        .contentTransition(.opacity)
                        .animation(Motion.resolve(Motion.settle, reduceMotion), value: activity.isFirstLoadPending)
                }
                Spacer(minLength: 0)
                ZoneStrip(minutes: scores.days[day]?.strain?.zoneMinutes)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Blank while the first load runs, so it never says "No floors
    /// recorded" just before the floors arrive.
    private func floorsLine(_ detail: ActivityStore.DayDetail?) -> String {
        if activity.isFirstLoadPending { return " " }
        guard let flights = detail?.flights else { return "No floors recorded" }
        return flights == 1 ? "1 floor climbed" : "\(Int(flights)) floors climbed"
    }
}

/// Five small bars for time in each heart rate zone, coloured cool to hot.
struct ZoneStrip: View {
    let minutes: [Double]?
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        let values = minutes ?? Array(repeating: 0, count: 5)
        let peak = max(values.max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(values.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(values[index] > 0 ? theme.zone(index + 1) : theme.rule)
                        .frame(height: max(4, 28 * values[index] / peak * (grown ? 1 : 0)))
                        .frame(maxWidth: .infinity)
                        .animation(reduceMotion ? nil : Motion.pop.delay(0.5 + Double(index) * 0.06), value: grown)
                }
            }
            .frame(height: 28, alignment: .bottom)
            .onAppear { grown = true }
            Text(minutes == nil ? "Heart zones need a Watch" : "Heart zones")
                .font(Typography.micro)
                .foregroundStyle(theme.tertiaryText)
        }
        .accessibilityLabel("Minutes in heart rate zones")
        .accessibilityValue(values.enumerated().map { "zone \($0.offset + 1), \(Int($0.element)) minutes" }.joined(separator: ", "))
    }
}

struct VitalsGrid: View {
    let day: DayKey
    @Environment(ScoresStore.self) private var scores
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme

    var body: some View {
        let entry = scores.days[day] ?? ScoresStore.Day()
        let usualHRV = scores.usual(.variability, before: day)
        let usualResting = scores.usual(.resting, before: day)
        let pending = scores.isFirstLoadPending(access: activity.access)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)], spacing: Space.s) {
            VitalTile(
                title: "HRV", symbol: "waveform.path.ecg", tint: theme.recovery,
                value: entry.hrv.map { "\(Int($0.rounded()))" }, unit: "ms",
                note: compare(entry.hrv, usualHRV, unit: "ms"),
                isLoading: pending
            )
            VitalTile(
                title: "Resting HR", spokenTitle: "Resting heart rate", symbol: "heart.fill", tint: theme.strain,
                value: entry.restingHeartRate.map { "\(Int($0.rounded()))" }, unit: "bpm",
                note: compare(entry.restingHeartRate, usualResting, unit: "bpm"),
                isLoading: pending
            )
            VitalTile(
                title: "Time asleep", symbol: "bed.double.fill", tint: theme.sleep,
                value: entry.night.map { ScoreCopy.duration($0.asleep) }, unit: nil,
                note: entry.night?.bedtime.map { "Fell asleep \($0.formatted(date: .omitted, time: .shortened))" },
                isLoading: pending
            )
            VitalTile(
                title: "Sleep efficiency", symbol: "percent", tint: theme.sleep,
                value: entry.night?.efficiency.map { "\(Int(($0 * 100).rounded()))" }, unit: "%",
                note: entry.night.map { "Awake \(ScoreCopy.duration($0.awake))" },
                isLoading: pending
            )
        }
    }

    private func compare(_ value: Double?, _ baseline: Double?, unit: String) -> String? {
        guard let value, let baseline else { return nil }
        let delta = Int((value - baseline).rounded())
        if delta == 0 { return "Same as usual" }
        return "\(delta > 0 ? "+" : "")\(delta) \(unit) vs usual"
    }
}

struct VitalTile: View {
    let title: String
    /// What VoiceOver reads when the title is abbreviated.
    var spokenTitle: String? = nil
    let symbol: String
    let tint: Color
    let value: String?
    let unit: String?
    let note: String?
    /// While the first scores load, an empty tile is waiting, not empty.
    var isLoading = false
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.xs) {
                CardTitle(title: title, symbol: symbol, tint: tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value ?? "–")
                        .font(Typography.metric)
                        .foregroundStyle(value == nil ? theme.tertiaryText : theme.primaryText)
                        .contentTransition(.numericText())
                        .animation(Motion.resolve(Motion.settle, reduceMotion), value: value)
                    if let unit, value != nil {
                        Text(unit).font(Typography.caption).foregroundStyle(theme.secondaryText)
                    }
                }
                Text(note ?? (value == nil && !isLoading ? "No data" : " "))
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .contentTransition(.opacity)
                    .animation(Motion.resolve(Motion.settle, reduceMotion), value: isLoading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenTitle ?? title)
        .accessibilityValue(isLoading ? "Loading" : [value.map { "\($0) \(unit ?? "")" } ?? "No data", note].compactMap { $0 }.joined(separator: ", "))
    }
}

struct WalkCard: View {
    /// Today passes its namespace so the card zooms open into the plan.
    var zoom: Namespace.ID? = nil
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(PlanStore.self) private var plans
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.theme) private var theme

    var body: some View {
        // Same target and pace as the Plan screen, so the two never disagree.
        let plan = plans.active
        let target = plans.stepTarget(on: activity.today, goal: preferences.stepGoal())
        let remaining = max(0, target - Int(activity.todaySteps ?? 0))
        let pace = plan?.pace ?? .steady
        let next = WalkWindowRecommender.recommend(
            conditions.request(remainingSteps: remaining, pace: pace, preferredHours: preferences.snapshot.preferredWalkingHours)
        ).first
        NavigationLink(value: TodayRoute.plan) {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    CardTitle(title: plan == nil ? "Next walk" : "Walking plan", symbol: "map.fill", tint: theme.activity) { DisclosureMark() }
                    if let next {
                        Text("\(next.start.formatted(date: .omitted, time: .shortened)), about \(next.minutes) min")
                            .font(Typography.metricSmall)
                            .foregroundStyle(theme.primaryText)
                        Text(detail(for: next, remaining: remaining, pace: pace, inPlan: plan != nil))
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                            .multilineTextAlignment(.leading)
                    } else {
                        Text(remaining == 0
                             ? (plan == nil ? "Step goal done for today." : "Today's plan target is done.")
                             : "No time left in your walking hours today.")
                            .font(Typography.label)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
            }
            .zoomSource(TodayRoute.plan, in: zoom)
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your walking plan")
    }

    /// Says plainly when one walk won't be enough, rather than implying it is.
    private func detail(for walk: WalkWindow, remaining: Int, pace: WalkingPace, inPlan: Bool) -> String {
        let scope = inPlan ? " in today's plan" : ""
        let amount = walk.coversRemaining
            ? "Covers the \(remaining.formatted()) steps left\(scope)"
            : "Adds about \(walk.steps.formatted()) of the \(remaining.formatted()) steps left\(scope)"
        return walk.reason == .fitsGoal ? "\(amount) at a \(pace.rawValue) pace." : "\(walk.explanation). \(amount)."
    }
}

/// Shown until Apple Health has been asked for. Test builds also offer
/// sample data here, for simulators that have no Health data.
struct HealthPrompt: View {
    @Environment(ActivityStore.self) private var activity
    @Environment(Preferences.self) private var preferences
    @Environment(ScoresStore.self) private var scores
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(spacing: Space.xs) {
                    ForEach(ScoreKind.allCases) { kind in
                        ZStack {
                            Circle().stroke(kind.tint(theme).opacity(0.16), lineWidth: 5)
                            RingArc(progress: decorativeFill(kind), tint: kind.tint(theme), lineWidth: 5)
                            Image(systemName: kind.symbol)
                                .font(.system(.caption, weight: .bold))
                                .foregroundStyle(kind.tint(theme))
                        }
                        .padding(2.5)
                        .frame(width: 44, height: 44)
                    }
                }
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
                #if DEBUG
                Button("Use sample data instead") {
                    Haptics.commit()
                    model.setSampleData(true)
                }
                .font(.app(.subheadline, weight: .semibold))
                .foregroundStyle(theme.secondaryText)
                .frame(maxWidth: .infinity, minHeight: 44)
                #endif
            }
        }
        .padding(.top, Space.l)
    }

    /// Fixed fills for the decorative rings. Not data.
    private func decorativeFill(_ kind: ScoreKind) -> Double {
        switch kind {
        case .sleep: 0.72
        case .recovery: 0.64
        case .strain: 0.38
        }
    }
}
