import SwiftUI
import ProjectGoKit

/// Settings, grouped by what people come here to do: change a goal, change
/// how the app looks, manage reminders, and check privacy.
struct SettingsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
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
                RemindersSection()
                WalkSuggestionsSection()
                health
                about
                #if DEBUG
                TestBuildSection()
                #endif
            }
            .scrollContentBackground(.hidden)
            .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
            .navigationTitle("You")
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
            Text("Steps, sleep, heart rate, HRV and energy are read from Health and turned into scores on this iPhone. Water you log is saved to Health. Nothing is sent anywhere unless you share a summary with the coach.")
        }
    }

    private var about: some View {
        Section("About") {
            LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
            Text("No accounts, no ads, no subscriptions. Every feature is free.")
                .font(Typography.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<PreferencesSnapshot, Value>) -> Binding<Value> {
        Binding(
            get: { preferences.snapshot[keyPath: keyPath] },
            set: { newValue in preferences.update { $0[keyPath: keyPath] = newValue } }
        )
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

    var body: some View {
        let reminders = preferences.snapshot.reminders
        Section {
            Toggle("Water reminders", isOn: reminderBinding(\.waterEnabled))
            if reminders.waterEnabled {
                Stepper("Every \(reminders.waterIntervalHours) h", value: reminderBinding(\.waterIntervalHours), in: 1...4)
                Stepper("From \(hourLabel(reminders.waterWindowStartHour))", value: reminderBinding(\.waterWindowStartHour), in: 5...(reminders.waterWindowEndHour - 1))
                Stepper("Until \(hourLabel(reminders.waterWindowEndHour))", value: reminderBinding(\.waterWindowEndHour), in: (reminders.waterWindowStartHour + 1)...23)
            }
            Toggle("Evening streak nudge", isOn: reminderBinding(\.streakEnabled))
        } header: {
            Text("Reminders")
        } footer: {
            Text("Reminders are local notifications. You'll be asked for permission the first time you turn one on. The streak nudge is skipped on days you've already hit your goal, as long as the app has been opened that day.")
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
                let goalMet = GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal())).isComplete
                Task {
                    if settings.waterEnabled || settings.streakEnabled { _ = await scheduler.requestPermission() }
                    await scheduler.apply(settings, goalMetToday: goalMet)
                }
            }
        )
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
