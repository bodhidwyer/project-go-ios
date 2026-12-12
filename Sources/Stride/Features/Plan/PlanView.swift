import SwiftUI
import Charts
import ProjectGoKit

/// Walking plans. With no plan running this screen builds one; with a plan
/// running it shows today's target, the week, and how it's going.
struct PlanView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(ActivityStore.self) private var activity
    @Environment(Preferences.self) private var preferences
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.theme) private var theme
    @State private var isCreating = false

    var body: some View {
        Group {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    if let plan = plans.current {
                        ActivePlanSection(plan: plan, onNewPlan: { isCreating = true })
                            .entrance(0)
                    } else {
                        EmptyPlan(onCreate: { isCreating = true })
                            .entrance(0)
                    }
                    WalkWindowsList(windows: WalkWindowRecommender.recommend(walkRequest))
                        .padding(Space.page)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.sheet, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
                        .entrance(3)
                    NavigationLink {
                        ZoneWalksView()
                    } label: {
                        Card {
                            HStack(spacing: Space.s) {
                                Image(systemName: "heart.circle")
                                    .font(.system(.title3, weight: .semibold))
                                    .foregroundStyle(theme.strain)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Zone walks on Apple Watch · Plus")
                                        .font(Typography.label.weight(.semibold))
                                        .foregroundStyle(theme.primaryText)
                                    Text("Walk in a heart-rate zone, with a tap when you drift out")
                                        .font(Typography.caption)
                                        .foregroundStyle(theme.secondaryText)
                                }
                                Spacer(minLength: Space.xs)
                                DisclosureMark()
                            }
                        }
                    }
                    .buttonStyle(CardButtonStyle())
                    .entrance(3)
                    if !plans.past.isEmpty {
                        PastPlans(plans: plans.past)
                            .entrance(4)
                    }
                }
                .padding(.horizontal, Space.page)
                .padding(.bottom, Space.xxl)
            }
            .scrollIndicators(.hidden)
            .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
            .navigationTitle("Plan")
            .sheet(isPresented: $isCreating) {
                PlanBuilder()
                    .environment(\.theme, theme)
            }
        }
    }

    /// Sized to today's plan target when a plan is running, otherwise the goal.
    private var walkRequest: WalkWindowRequest {
        let target = plans.stepTarget(on: activity.today, goal: preferences.stepGoal())
        let remaining = max(0, target - Int(activity.todaySteps ?? 0))
        return conditions.request(remainingSteps: remaining, pace: plans.active?.pace ?? .steady, preferredHours: preferences.snapshot.preferredWalkingHours)
    }
}

private struct EmptyPlan: View {
    let onCreate: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Build up, one week at a time")
                .font(Typography.sectionTitle)
                .foregroundStyle(theme.canvasText)
            Text("Pick a daily step target and how long you want to take. The plan starts from what you walk now and raises the bar by no more than 10% a week, within the time you say you have.")
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)
            Button("Make a plan", action: onCreate)
                .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
                .padding(.top, Space.xs)
        }
        .padding(.top, Space.m)
    }
}

// MARK: - Active plan

private struct ActivePlanSection: View {
    let plan: WalkingPlanRecord
    let onNewPlan: () -> Void

    @Environment(PlanStore.self) private var plans
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme
    @State private var confirmEnd = false

    private let calendar = Calendar.current

    var body: some View {
        let schedule = plan.schedule
        let today = activity.today
        let offset = schedule.offset(of: today, calendar: calendar)
        let week = schedule.week(containing: today, calendar: calendar)
        let adjustedWeeks = plan.weeks.map { item in
            guard plan.recoveryWeeks?.contains(item.index) == true else { return item }
            return WalkingPlanWeek(index: item.index, dailyTarget: max(plan.baseline, Int((Double(item.dailyTarget) * 0.8).rounded(.down))), extraMinutes: Int((Double(item.extraMinutes) * 0.8).rounded(.down)))
        }
        let adherence = PlanAdherence(start: schedule.start, weeks: adjustedWeeks, steps: activity.dailySteps, today: today, calendar: calendar)

        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text(headline(offset: offset, weeks: schedule.weeks.count))
                    .font(Typography.label)
                    .foregroundStyle(theme.canvasSecondaryText)
                if plan.status == .paused {
                    Text("Paused")
                        .font(Typography.hero(56))
                        .foregroundStyle(theme.canvasText)
                    Text("The schedule moves back by however long the pause lasts.")
                        .font(Typography.label)
                        .foregroundStyle(theme.canvasSecondaryText)
                } else if let week {
                    let steps = activity.todaySteps ?? 0
                    let target = plan.target(on: today) ?? week.dailyTarget
                    let progress = GoalProgress(value: steps, goal: Double(target))
                    HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                        Text(Int(steps).formatted())
                            .font(Typography.hero(56))
                            .foregroundStyle(theme.canvasText)
                            .contentTransition(.numericText(value: steps))
                        Text("/ \(target.formatted())")
                            .font(Typography.label)
                            .foregroundStyle(theme.canvasSecondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(Int(steps)) of today's plan target, \(target) steps")
                    TrackBar(fraction: progress.fraction, tint: theme.activity, track: theme.rule, fillsOnAppear: true)
                    Text(progress.isComplete
                         ? "Today's plan target is done."
                         : "About \(minutes(for: progress.remaining)) more minutes at a \(plan.pace.rawValue) pace.")
                        .font(Typography.label)
                        .foregroundStyle(theme.canvasSecondaryText)
                    if plan.recoveryWeeks?.contains(week.index) == true {
                        Label("Lighter recovery block · this week's target is adjusted.", systemImage: "leaf.fill")
                            .font(Typography.caption)
                            .foregroundStyle(theme.recovery)
                    }
                } else {
                    Text("This plan has finished.")
                        .font(Typography.sectionTitle)
                        .foregroundStyle(theme.canvasText)
                }
            }
            .padding(.top, Space.m)

            VStack(alignment: .leading, spacing: Space.l) {
                HStack(spacing: 0) {
                    Metric(value: adherence.rate.map { $0.formatted(.percent.precision(.fractionLength(0))) }, unit: nil, label: "Days on target")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Metric(value: "\(adherence.daysOnTarget) of \(adherence.daysElapsed)", unit: nil, label: "So far")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Metric(value: plan.weeks.last?.dailyTarget.formatted(), unit: nil, label: "Final target")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                PlanWeeksChart(weeks: schedule.weeks, currentIndex: week?.index)
                    .frame(height: 140)
                actions
            }
            .padding(Space.page)
            .background(theme.sheet, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))

            if services.plus.isUnlocked, let week = schedule.week(containing: today, calendar: calendar) {
                recoveryBlock(plan: plan, week: week)
            }
        }
        .confirmationDialog("End this plan?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End plan", role: .destructive) { plans.end(plan) }
        } message: {
            Text("It moves to past plans. Your step history isn't affected.")
        }
    }

    private var actions: some View {
        HStack(spacing: Space.s) {
            if plan.status == .paused {
                Button("Resume") { plans.resume(plan); Haptics.commit() }
                    .buttonStyle(ChipButtonStyle(tint: theme.sheetActivity, label: theme.sheetOnAccent))
            } else {
                Button("Pause") { plans.pause(plan); Haptics.tick() }
                    .buttonStyle(ChipButtonStyle(tint: theme.primaryText, isSelected: false))
            }
            Button("End") { confirmEnd = true }
                .buttonStyle(ChipButtonStyle(tint: theme.primaryText, isSelected: false))
            Spacer()
            Button("New plan", action: onNewPlan)
                .buttonStyle(ChipButtonStyle(tint: theme.primaryText, isSelected: false))
        }
    }

    private func recoveryBlock(plan: WalkingPlanRecord, week: WalkingPlanWeek) -> some View {
        let selected = plan.recoveryWeeks?.contains(week.index) == true
        let start = activity.today.adding(days: -6, calendar: calendar)
        let recovery = (start...activity.today).days(calendar: calendar).compactMap { scores.days[$0]?.recovery?.value }
        let average = recovery.isEmpty ? nil : recovery.reduce(0, +) / recovery.count
        return VStack(alignment: .leading, spacing: Space.s) {
            Label("Recovery-aware week · Plus", systemImage: "leaf")
                .font(Typography.label.weight(.semibold))
                .foregroundStyle(theme.recovery)
            Text(average.map { "Your available recovery average over seven days is \($0)%. Use the lighter block if it suits how you feel." } ?? "No recent recovery scores are available. You can still choose a lighter week based on how you feel.")
                .font(Typography.caption)
                .foregroundStyle(theme.secondaryText)
            Button(selected ? "Remove lighter week" : "Use a lighter week") {
                plans.setRecoveryBlock(plan, week: week.index, enabled: !selected)
                Haptics.tick()
            }
            .buttonStyle(ChipButtonStyle(tint: theme.recovery, label: theme.onAccent))
        }
        .padding(Space.page)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.sheet, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
    }

    private func headline(offset: Int?, weeks: Int) -> String {
        guard let offset else {
            return activity.today < plan.start
                ? "Starts \(plan.start.startDate().formatted(date: .abbreviated, time: .omitted))"
                : "All \(weeks) weeks done"
        }
        return "Week \(offset / 7 + 1) of \(weeks) · day \(offset + 1)"
    }

    private func minutes(for steps: Double) -> Int {
        Int((steps / plan.pace.cadence).rounded(.up))
    }
}

/// Weekly targets as a staircase. The current week is in the accent. The
/// steps rise one after another the first time the chart appears.
struct PlanWeeksChart: View {
    let weeks: [WalkingPlanWeek]
    let currentIndex: Int?
    var onCanvas = false
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        let text = onCanvas ? theme.canvasSecondaryText : theme.secondaryText
        // Fixed from the real targets, so the bars grow rather than the
        // axis rescaling around them.
        let top = ((weeks.map(\.dailyTarget).max() ?? 0) / 1_000 + 1) * 1_000
        Chart(weeks, id: \.index) { week in
            BarMark(x: .value("Week", "\(week.index + 1)"), y: .value("Target", grown ? week.dailyTarget : 0))
                .foregroundStyle(week.index == currentIndex ? accent : accent.opacity(0.35))
                .cornerRadius(4)
                .accessibilityLabel("Week \(week.index + 1)")
                .accessibilityValue("\(week.dailyTarget) steps a day")
        }
        .chartYScale(domain: 0...top)
        .onAppear {
            guard !grown else { return }
            withAnimation(Motion.resolve(Motion.rise.delay(0.35), reduceMotion)) { grown = true }
        }
        .chartXAxis {
            AxisMarks { _ in AxisValueLabel().foregroundStyle(text) }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine().foregroundStyle(onCanvas ? theme.rule : theme.sheetRule)
                AxisValueLabel().foregroundStyle(text)
            }
        }
    }

    private var accent: Color {
        onCanvas ? theme.activity : theme.sheetActivity
    }
}

private struct PastPlans: View {
    let plans: [WalkingPlanRecord]
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "Past plans")
            ForEach(plans) { plan in
                let adherence = PlanAdherence(start: plan.start, weeks: plan.weeks, steps: activity.dailySteps, today: activity.today)
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(plan.weeks.count) weeks to \(plan.weeks.last?.dailyTarget.formatted() ?? "–")")
                            .font(Typography.label.weight(.semibold))
                            .foregroundStyle(theme.primaryText)
                        Text("Started \(plan.start.startDate().formatted(date: .abbreviated, time: .omitted))")
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                    Spacer()
                    Text(adherence.rate.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–")
                        .font(Typography.metric)
                        .foregroundStyle(theme.primaryText)
                        .accessibilityLabel("Days on target")
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(Space.page)
        .background(theme.sheet, in: RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
    }
}

// MARK: - Builder

/// Two steps: choose the inputs, then review the draft before starting.
/// The draft explains where its starting point came from.
struct PlanBuilder: View {
    @Environment(FeatureServices.self) private var services
    @Environment(PlanStore.self) private var plans
    @Environment(ActivityStore.self) private var activity
    @Environment(Preferences.self) private var preferences
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var target = 10_000
    @State private var weeks = 6
    @State private var minutes = 30
    @State private var walkingDays = 5
    @State private var pace: WalkingPace = .steady
    @State private var selfReported = 4_000

    var body: some View {
        let draft = WalkingPlanner.makePlan(request, history: activity.dailySteps, today: activity.today)
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $target, in: GoalLimits.steps, step: GoalLimits.stepIncrement) {
                        LabeledContent("Daily target", value: target.formatted())
                    }
                    Stepper(value: $weeks, in: WalkingPlanRequest.weekRange) {
                        LabeledContent("Length", value: "\(weeks) weeks")
                    }
                    Stepper(value: $minutes, in: WalkingPlanRequest.minutesRange, step: 5) {
                        LabeledContent("Time for walking", value: "\(minutes) min a day")
                    }
                    Stepper(value: $walkingDays, in: 2...7) {
                        LabeledContent("Walking days", value: "\(walkingDays) days a week")
                    }
                    Picker("Pace", selection: $pace) {
                        Text("Easy").tag(WalkingPace.easy)
                        Text("Steady").tag(WalkingPace.steady)
                        Text("Brisk").tag(WalkingPace.brisk)
                    }
                    if WalkingPlanner.baseline(from: activity.dailySteps, today: activity.today) == nil {
                        Stepper(value: $selfReported, in: 1_000...30_000, step: 500) {
                            LabeledContent("You walk about", value: "\(selfReported.formatted()) a day")
                        }
                    }
                }

                Section("Your plan") {
                    Text(baselineExplanation(draft))
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                    if !draft.raisesTheBar {
                        Label("You already walk about \(draft.baseline.formatted()) steps a day. Pick a higher daily target to build on that.", systemImage: "arrow.up.right.circle")
                            .font(Typography.caption)
                            .foregroundStyle(theme.warning)
                    } else if draft.wasTargetReduced {
                        Label("\(draft.requestedTarget.formatted()) isn't reachable in \(weeks) weeks without ramping faster than 10% a week or walking longer than \(minutes) minutes. This plan gets you to \(draft.achievableTarget.formatted()).", systemImage: "exclamationmark.triangle")
                            .font(Typography.caption)
                            .foregroundStyle(theme.warning)
                    }
                    PlanWeeksChart(weeks: draft.weeks, currentIndex: 0)
                        .frame(height: 140)
                        .padding(.vertical, Space.xs)
                    ForEach(draft.weeks, id: \.index) { week in
                        LabeledContent("Week \(week.index + 1)") {
                            Text("\(week.dailyTarget.formatted()) steps · +\(week.extraMinutes) min")
                                .monospacedDigit()
                        }
                    }
                }

                Section {
                    if services.plus.isUnlocked {
                        ForEach(preferences.snapshot.savedWalkPresets) { preset in
                            Button {
                                apply(preset)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(preset.name)
                                    Text("\(preset.targetSteps.formatted()) steps · \(preset.weeks) weeks · \(preset.walkingDaysPerWeek) days/week")
                                        .font(.app(.caption)).foregroundStyle(.secondary)
                                    if let hours = preset.preferredWalkingHours {
                                        Text("Walk window · \(hours.lowerBound):00–\(hours.upperBound):00")
                                            .font(.app(.caption2)).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        Button("Save current settings", systemImage: "bookmark") { savePreset() }
                            .disabled(preferences.snapshot.savedWalkPresets.count >= 5)
                    } else {
                        NavigationLink {
                            StoreView(feature: .savedPlans)
                        } label: {
                            Label("Save up to five walking presets", systemImage: "lock.fill")
                        }
                    }
                } header: {
                    Text("Saved plan presets · Plus")
                } footer: {
                    if services.plus.isUnlocked {
                        Text("Presets save your target, duration, available time and pace on this iPhone.")
                    }
                }
            }
            .navigationTitle("New plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        plans.start(draft, request: request)
                        Haptics.commit()
                        dismiss()
                    }
                    .bold()
                    .disabled(!draft.raisesTheBar)
                }
            }
        }
        .onAppear {
            target = max(target, preferences.stepGoal())
            // Open on a target that's a real step up from what they walk now.
            if let found = WalkingPlanner.baseline(from: activity.dailySteps, today: activity.today), target <= found.0 {
                target = WalkingPlanner.suggestedTarget(baseline: found.0)
            }
        }
        .task { await services.purchases.load() }
    }

    private var request: WalkingPlanRequest {
        WalkingPlanRequest(targetDailySteps: target, weeks: weeks, availableMinutesPerDay: minutes, pace: pace, walkingDaysPerWeek: walkingDays, selfReportedDailySteps: selfReported)
    }

    private func savePreset() {
        preferences.update { snapshot in
            let number = snapshot.savedWalkPresets.count + 1
            snapshot.savedWalkPresets.append(SavedWalkPreset(
                name: "Walk plan \(number)",
                targetSteps: target,
                weeks: weeks,
                minutesPerDay: minutes,
                pace: pace,
                walkingDaysPerWeek: walkingDays,
                selfReportedDailySteps: selfReported,
                preferredWalkingHours: preferences.snapshot.preferredWalkingHours
            ))
        }
        Haptics.commit()
    }

    private func apply(_ preset: SavedWalkPreset) {
        target = preset.targetSteps
        weeks = preset.weeks
        minutes = preset.minutesPerDay
        pace = preset.pace
        walkingDays = preset.walkingDaysPerWeek
        selfReported = preset.selfReportedDailySteps
        if let hours = preset.preferredWalkingHours {
            preferences.update { $0.preferredWalkingHours = hours }
        }
        Haptics.tick()
    }

    private func baselineExplanation(_ draft: WalkingPlanDraft) -> String {
        switch draft.baselineSource {
        case .history(let days):
            return "Starts from \(draft.baseline.formatted()) steps, the middle value of your last \(days) recorded days. Targets rise at most 10% a week and never ask for more than \(minutes) extra minutes a day."
        case .selfReported:
            return "There isn't two weeks of step history yet, so the plan starts from the \(draft.baseline.formatted()) steps you entered."
        case .defaultEstimate:
            return "With no step history, the plan starts from an estimate of \(draft.baseline.formatted()) steps."
        }
    }
}
