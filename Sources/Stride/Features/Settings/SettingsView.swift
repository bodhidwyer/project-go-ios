import SwiftUI
import ProjectGoKit
import WidgetKit
import StrideShared

/// Settings, grouped by what people come here to do: change a goal, change
/// how the app looks, manage reminders, and check privacy.
struct SettingsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(AppModel.self) private var model
    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ProfileHeader()
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                Section {
                    NavigationLink {
                        AchievementsView()
                    } label: {
                        Label("Achievements", systemImage: "rosette")
                    }
                    NavigationLink {
                        StreaksView()
                    } label: {
                        Label("Streak history", systemImage: "flame")
                    }
                    NavigationLink {
                        PlanView()
                    } label: {
                        Label("Walking plan", systemImage: "map")
                    }
                }
                goals
                bodySection
                appearance
                widgets
                RemindersSection()
                SleepRoutineSection()
                WalkSuggestionsSection()
                health
                Section("Your data") {
                    NavigationLink {
                        LocalBackupView()
                    } label: {
                        Label("Backup and restore", systemImage: "externaldrive")
                    }
                }
                ProtectedSettingsSection()
                about
                #if DEBUG
                TestBuildSection()
                #endif
            }
            .scrollContentBackground(.hidden)
            .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
            .navigationTitle("You")
            .task { await services.purchases.load() }
        }
    }

    private var goals: some View {
        Section("Goals") {
            Stepper(
                value: Binding(get: { preferences.stepGoal() }, set: { preferences.setStepGoal($0); Haptics.tick() }),
                in: GoalLimits.steps, step: GoalLimits.stepIncrement
            ) {
                LabeledContent("Daily steps", value: preferences.stepGoal().formatted())
            }
            Stepper(
                value: Binding(get: { preferences.waterGoal() }, set: { preferences.setWaterGoal($0); Haptics.tick() }),
                in: GoalLimits.waterMillilitres, step: GoalLimits.waterIncrementMillilitres
            ) {
                LabeledContent("Daily water", value: VolumeFormat.short(preferences.waterGoal(), preferences.snapshot.volumeUnit))
            }
            Picker("Today's focus", selection: binding(\.dailyFocus)) {
                ForEach(DailyFocus.allCases, id: \.self) { focus in
                    Text(focus.title).tag(focus)
                }
            }
            NavigationLink("Goals by weekday") {
                WeekdayGoalsView()
            }
            NavigationLink("Adaptive hydration · Plus") {
                HydrationGoalSuggestionView()
            }
            NavigationLink("Today dashboard") {
                DashboardSettingsView()
            }
            Text("Goal changes count from today. Past days keep the goal they had, so your streak history stays honest.")
                .font(Typography.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Sleep need and birth year feed the sleep and strain scores.
    private var bodySection: some View {
        Section {
            Stepper(value: binding(\.sleepNeedHours), in: 6...10, step: 0.25) {
                LabeledContent("Sleep need", value: ScoreCopy.duration(preferences.snapshot.sleepNeedHours * 3_600))
            }
            Picker("Birth year", selection: Binding(
                get: { preferences.snapshot.birthYear ?? 0 },
                set: { value in preferences.update { $0.birthYear = value == 0 ? nil : value } }
            )) {
                Text("From Health").tag(0)
                let year = Calendar.current.component(.year, from: .now)
                ForEach((year - 90...year - 13).reversed(), id: \.self) { y in
                    Text(String(y)).tag(y)
                }
            }
        } header: {
            Text("Body")
        } footer: {
            Text("Sleep need sets what counts as a full night. Birth year is only used to estimate your maximum heart rate for strain when Apple Health doesn't have it.")
        }
    }

    private var appearance: some View {
        Section("Appearance") {
            ThemePicker()
            Picker("Water units", selection: binding(\.volumeUnit)) {
                Text("Millilitres").tag(VolumeUnit.millilitres)
                Text("Fluid ounces").tag(VolumeUnit.fluidOunces)
            }
            Picker("Distance", selection: binding(\.distanceUnit)) {
                Text("Kilometres").tag(DistanceUnit.kilometres)
                Text("Miles").tag(DistanceUnit.miles)
            }
            Toggle("Haptic feedback", isOn: binding(\.hapticsEnabled))
        }
    }

    private var widgets: some View {
        Section {
            Picker("Refresh fallback", selection: binding(\.widgetRefreshMinutes)) {
                Text("Every 15 minutes").tag(15)
                Text("Every 30 minutes").tag(30)
                Text("Every hour").tag(60)
            }
            if services.plus.isUnlocked {
                Picker("Widget look", selection: binding(\.widgetAppearance)) {
                    ForEach(WidgetAppearance.allCases) { appearance in
                        Text(appearance.title).tag(appearance)
                    }
                }
                ForEach(WidgetDetailMetric.allCases) { metric in
                    Toggle(metric.title, isOn: Binding(
                        get: { preferences.snapshot.widgetDetailMetrics.contains(metric) },
                        set: { enabled in
                            preferences.update { snapshot in
                                if enabled, !snapshot.widgetDetailMetrics.contains(metric) {
                                    snapshot.widgetDetailMetrics.append(metric)
                                } else if !enabled, snapshot.widgetDetailMetrics.count > 1 {
                                    snapshot.widgetDetailMetrics.removeAll { $0 == metric }
                                }
                            }
                        }
                    ))
                }
            } else {
                NavigationLink {
                    StoreView(feature: .widgetPacks)
                } label: {
                    Label("Unlock widget color packs · Plus", systemImage: "sparkles")
                }
            }
        } header: {
            Text("Widgets")
        } footer: {
            Text("Choose Steps, Water or Steps + Sips when adding a widget. iOS decides the exact refresh time; this sets the fallback interval. Plus adds color packs and lets you choose the large widget's stat strip.")
        }
        .onAppear { publishWidgetPreferences() }
        .onChange(of: preferences.snapshot.widgetRefreshMinutes) { _, _ in publishWidgetPreferences() }
        .onChange(of: preferences.snapshot.widgetAppearance) { _, _ in publishWidgetPreferences() }
        .onChange(of: preferences.snapshot.widgetDetailMetrics) { _, _ in publishWidgetPreferences() }
        .onChange(of: preferences.snapshot.volumeUnit) { _, _ in publishWidgetPreferences() }
        .onChange(of: preferences.snapshot.distanceUnit) { _, _ in publishWidgetPreferences() }
    }

    private func publishWidgetPreferences() {
        let minutes = min(60, max(15, preferences.snapshot.widgetRefreshMinutes))
        StrideShared.defaults?.set(minutes, forKey: StrideShared.widgetRefreshMinutesKey)
        StrideShared.defaults?.set(preferences.snapshot.widgetAppearance.rawValue, forKey: StrideShared.widgetAppearanceKey)
        StrideShared.defaults?.set(preferences.snapshot.widgetDetailMetrics.map(\.rawValue), forKey: StrideShared.widgetMetricsKey)
        StrideShared.defaults?.set(preferences.snapshot.volumeUnit.rawValue, forKey: StrideShared.widgetVolumeUnitKey)
        StrideShared.defaults?.set(preferences.snapshot.distanceUnit.rawValue, forKey: StrideShared.widgetDistanceUnitKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @ViewBuilder
    private var health: some View {
        Section {
            if model.isSampleData {
                Text("Sample data is on, so Apple Health isn't used. Turn it off under Test build to go back to your real data.")
            } else {
                switch activity.access {
                case .unavailable:
                    Text("Apple Health isn't available on this device. Water logging still works.")
                case .notDetermined:
                    Button("Connect Apple Health") { Task { await activity.requestAccess() } }
                case .requested:
                    Text("To change what \(AppConfiguration.productName) can read, open the Health app, tap your profile, then Apps.")
                    Button("Open Health") {
                        if let url = URL(string: "x-apple-health://") { openURL(url) }
                    }
                }
            }
        } header: {
            Text("Apple Health")
        } footer: {
            Text("Steps, sleep, heart rate, HRV and energy are read from Health and turned into scores on this iPhone. Water you log is saved to Health. Coach prompts and any health summary are processed on device.")
        }
        Section("Wearables") {
            NavigationLink {
                WearablesView()
            } label: {
                Label("Connect a watch or ring", systemImage: "applewatch")
            }
        }
    }

    private var about: some View {
        Section("About") {
            LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
            Text("No accounts or ads. Stride includes free features, with an optional one-time Plus unlock.")
                .font(Typography.caption)
                .foregroundStyle(.secondary)
            Link(destination: URL(string: "https://github.com/bodhidwyer/project-go-ios/blob/feature/stride/PRIVACY.md")!) {
                Label("Privacy policy", systemImage: "hand.raised")
            }
            Link(destination: URL(string: "https://github.com/bodhidwyer/project-go-ios/issues")!) {
                Label("Support", systemImage: "questionmark.circle")
            }
        }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<PreferencesSnapshot, Value>) -> Binding<Value> {
        Binding(
            get: { preferences.snapshot[keyPath: keyPath] },
            set: { newValue in preferences.update { $0[keyPath: keyPath] = newValue } }
        )
    }
}

/// Your numbers at a glance at the top of You.
private struct ProfileHeader: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    var body: some View {
        let today = activity.today
        let streak = activity.streak(goalForDay: preferences.stepGoal(on:), graceDay: preferences.snapshot.streakGraceAppliedTo)
        let yearStart = Period.containing(today, kind: .year).days.lowerBound
        let stepsThisYear = activity.dailySteps.filter { $0.key >= yearStart }.values.reduce(0, +)
        let sleep = scores.historyKeys.compactMap { scores.days[$0]?.sleep?.value }
        let recovery = scores.historyKeys.compactMap { scores.days[$0]?.recovery?.value }
        VStack(spacing: Space.s) {
            HStack(spacing: Space.s) {
                ProfileStat(symbol: "flame.fill", tint: theme.strain, value: "\(streak.current)", label: "Day streak")
                ProfileStat(symbol: "trophy.fill", tint: theme.activity, value: "\(streak.longest)", label: "Best streak")
            }
            HStack(spacing: Space.s) {
                ProfileStat(symbol: "figure.walk", tint: theme.activity, value: compact(stepsThisYear), label: "Steps this year")
                ProfileStat(symbol: "moon.fill", tint: theme.sleep, value: average(sleep), label: "Average sleep")
            }
            HStack(spacing: Space.s) {
                ProfileStat(symbol: "bolt.heart.fill", tint: theme.recovery, value: average(recovery), label: "Average recovery")
                ProfileStat(symbol: "calendar", tint: theme.hydration, value: "\(activity.dailySteps.count)", label: "Days of history")
            }
            Text("Averages cover the last two weeks.")
                .font(Typography.caption)
                .foregroundStyle(theme.tertiaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.xxs)
        }
        .padding(.vertical, Space.xs)
    }

    private func average(_ values: [Int]) -> String {
        guard !values.isEmpty else { return "–" }
        return "\(values.reduce(0, +) / values.count)%"
    }

    private func compact(_ value: Double) -> String {
        switch value {
        case 1_000_000...: "\((value / 1_000_000).formatted(.number.precision(.fractionLength(1))))M"
        case 10_000...: "\((value / 1_000).formatted(.number.precision(.fractionLength(0))))k"
        default: value.formatted(.number.precision(.fractionLength(0)))
        }
    }
}

private struct ProfileStat: View {
    let symbol: String
    let tint: Color
    let value: String
    let label: String
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: Space.s) {
            Image(systemName: symbol)
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(Typography.metricSmall)
                    .foregroundStyle(theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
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
        .accessibilityElement(children: .combine)
    }
}

private struct ThemePicker: View {
    @Environment(Preferences.self) private var preferences

    var body: some View {
        Picker("Appearance", selection: Binding(
            get: { preferences.snapshot.themeID },
            set: { value in preferences.update { $0.themeID = value }; Haptics.tick() }
        )) {
            ForEach(Theme.ID.allCases, id: \.self) { id in
                Text(id.label).tag(id)
            }
        }
    }
}

private struct RemindersSection: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    private let scheduler = ReminderScheduler()
    @State private var reminderFeedback: String?

    var body: some View {
        let reminders = preferences.snapshot.reminders
        Section {
            Toggle("Water reminders", isOn: reminderBinding(\.waterEnabled))
            if reminders.waterEnabled {
                Toggle("Pause during calendar events", isOn: Binding(
                    get: { preferences.snapshot.reminders.pauseWaterDuringCalendarEvents },
                    set: { enabled in
                        if !enabled {
                            preferences.update { $0.reminders.pauseWaterDuringCalendarEvents = false }
                            schedule(preferences.snapshot.reminders)
                            return
                        }
                        Task {
                            let granted = await CalendarReminderProvider.shared.requestAccess()
                            if granted {
                                preferences.update { $0.reminders.pauseWaterDuringCalendarEvents = true }
                                schedule(preferences.snapshot.reminders)
                                reminderFeedback = "Water reminders will skip calendar events."
                            } else {
                                reminderFeedback = "Allow Calendar access in iPhone Settings to pause reminders during events."
                            }
                        }
                    }
                ))
                Stepper("Every \(reminders.waterIntervalHours) h", value: reminderBinding(\.waterIntervalHours), in: 1...4)
                Stepper("Wake time \(hourLabel(reminders.waterWindowStartHour))", value: reminderBinding(\.waterWindowStartHour), in: 5...(reminders.waterWindowEndHour - 1))
                Stepper("Until \(hourLabel(reminders.waterWindowEndHour))", value: reminderBinding(\.waterWindowEndHour), in: (reminders.waterWindowStartHour + 1)...23)
                Stepper("Quiet hours start \(hourLabel(reminders.quietHoursStartHour))", value: reminderBinding(\.quietHoursStartHour), in: 0...23)
                Stepper("Quiet hours end \(hourLabel(reminders.quietHoursEndHour))", value: reminderBinding(\.quietHoursEndHour), in: 0...23)
                TextField("Reminder message", text: reminderBinding(\.waterReminderMessage), axis: .vertical)
                    .lineLimit(1...3)
                    .textInputAutocapitalization(.sentences)
                Toggle("Play a sound", isOn: reminderBinding(\.waterSoundEnabled))
                Button("Snooze next reminder for 1 hour") {
                    preferences.update { $0.reminders.waterSnoozedUntil = .now.addingTimeInterval(3_600) }
                    schedule(preferences.snapshot.reminders)
                    reminderFeedback = "Snoozed for one hour."
                    Haptics.tick()
                }
                Button(reminders.waterPausedOn == DayKey(.now) ? "Resume reminders today" : "Pause reminders today") {
                    preferences.update {
                        $0.reminders.waterPausedOn = $0.reminders.waterPausedOn == DayKey(.now) ? nil : DayKey(.now)
                    }
                    schedule(preferences.snapshot.reminders)
                    reminderFeedback = preferences.snapshot.reminders.waterPausedOn == DayKey(.now)
                        ? "Water reminders paused for today."
                        : "Water reminders resumed."
                    Haptics.tick()
                }
                if let reminderFeedback {
                    Text(reminderFeedback).font(Typography.caption).foregroundStyle(.secondary)
                }
            }
            Toggle("Evening streak nudge", isOn: reminderBinding(\.streakEnabled))
        } header: {
            Text("Reminders")
        } footer: {
            Text("Reminders are scheduled on this iPhone and follow Apple's notification routing to a paired Watch when it is being worn. Quiet hours apply to water and streak nudges. The water message can be changed, snoozed for an hour, or paused through today.")
        }
    }

    private func hourLabel(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    private func reminderBinding<Value>(_ keyPath: WritableKeyPath<ReminderSettings, Value>) -> Binding<Value> {
        Binding(
            get: { preferences.snapshot.reminders[keyPath: keyPath] },
            set: { newValue in
                preferences.update { $0.reminders[keyPath: keyPath] = newValue }
                let settings = preferences.snapshot.reminders
            let goalMet = GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal(on: activity.today))).isComplete
                schedule(settings, goalMet: goalMet)
            }
        )
    }

    private func schedule(_ settings: ReminderSettings, goalMet: Bool? = nil) {
        Task {
            if settings.waterEnabled || settings.streakEnabled { _ = await scheduler.requestPermission() }
            let met = goalMet ?? GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal())).isComplete
            await scheduler.apply(settings, goalMetToday: met)
        }
    }
}

/// Location is opt-in. With it off, walk suggestions still work from your
/// walking hours and remaining steps; they just can't mention light or rain.
private struct WalkSuggestionsSection: View {
    @Environment(Preferences.self) private var preferences
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Toggle("Use location", isOn: Binding(
                get: { preferences.snapshot.walkSuggestionsUseLocation },
                set: { newValue in
                    preferences.update { $0.walkSuggestionsUseLocation = newValue }
                    if newValue { conditions.requestPermission() }
                    Task { await conditions.refresh(enabled: newValue) }
                }
            ))
            if preferences.snapshot.walkSuggestionsUseLocation {
                switch conditions.status {
                case .denied:
                    Button("Allow location in Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                case .forecastUnavailable:
                    Text("Sunset times work, but the forecast couldn't load right now.")
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                default:
                    EmptyView()
                }
            }
            Stepper(value: hoursBinding(start: true), in: 5...12) {
                LabeledContent("Earliest walk", value: hourText(preferences.snapshot.preferredWalkingHours.lowerBound))
            }
            Stepper(value: hoursBinding(start: false), in: 16...23) {
                LabeledContent("Latest walk", value: hourText(preferences.snapshot.preferredWalkingHours.upperBound))
            }
        } header: {
            Text("Walk suggestions")
        } footer: {
            Text("With location on, sunset times are worked out on your iPhone and your approximate location is sent to Apple Weather for the forecast. It isn't stored by \(AppConfiguration.productName).")
        }
    }

    private func hoursBinding(start: Bool) -> Binding<Int> {
        Binding(
            get: {
                let hours = preferences.snapshot.preferredWalkingHours
                return start ? hours.lowerBound : hours.upperBound
            },
            set: { value in
                preferences.update { snapshot in
                    let hours = snapshot.preferredWalkingHours
                    snapshot.preferredWalkingHours = start
                        ? min(value, hours.upperBound - 1)...hours.upperBound
                        : hours.lowerBound...max(value, hours.lowerBound + 1)
                }
                Haptics.tick()
            }
        )
    }

    private func hourText(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }
}

#if DEBUG
/// Only in Debug builds. Lets a tester switch to sample data on a simulator
/// that has no Health data and can't pass launch arguments.
private struct TestBuildSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            Toggle("Use sample data", isOn: Binding(
                get: { model.isSampleData },
                set: { value in
                    Haptics.commit()
                    model.setSampleData(value)
                }
            ))
        } header: {
            Text("Test build")
        } footer: {
            Text("Switches straight away. Sample data is made up, kept in memory and never written to Apple Health. This section doesn't exist in release builds.")
        }
    }
}
#endif
