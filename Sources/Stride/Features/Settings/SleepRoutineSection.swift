import SwiftUI
import ProjectGoKit

struct SleepRoutineSection: View {
    @Environment(FeatureServices.self) private var services
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme
    @State private var feedback: String?

    private var isPlus: Bool { services.plus.isUnlocked }
    private var bedtime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(from: DateComponents(hour: preferences.snapshot.reminders.sleepBedtimeHour, minute: preferences.snapshot.reminders.sleepBedtimeMinute)) ?? .now
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                update { $0.reminders.sleepBedtimeHour = components.hour ?? 22; $0.reminders.sleepBedtimeMinute = components.minute ?? 0 }
            }
        )
    }

    var body: some View {
        Section {
            if isPlus {
                Toggle("Wind-down reminder", isOn: Binding(
                    get: { preferences.snapshot.reminders.sleepRoutineEnabled },
                    set: { enabled in Task { await setEnabled(enabled) } }
                ))
                DatePicker("Bedtime", selection: bedtime, displayedComponents: .hourAndMinute)
                Stepper("Start wind-down \(preferences.snapshot.reminders.windDownMinutes) min before", value: Binding(
                    get: { preferences.snapshot.reminders.windDownMinutes },
                    set: { minutes in update { $0.reminders.windDownMinutes = minutes } }
                ), in: 0...180, step: 15)
            } else {
                NavigationLink {
                    StoreView(feature: .windDown)
                } label: {
                    Label("Sleep schedule and wind-down · Plus", systemImage: "lock.fill")
                }
            }
            if let feedback {
                Text(feedback).font(Typography.caption).foregroundStyle(theme.secondaryText)
            }
        } header: {
            Text("Sleep routine")
        } footer: {
            Text("A local notification can mark the start of your wind-down. It follows your quiet hours and never sends sleep data anywhere.")
        }
        .task { await services.purchases.load() }
    }

    private func setEnabled(_ enabled: Bool) async {
        if enabled, !(await ReminderScheduler().requestPermission()) {
            feedback = "Allow notifications in iPhone Settings to use the wind-down reminder."
            return
        }
        update { $0.reminders.sleepRoutineEnabled = enabled }
        await schedule()
        feedback = enabled ? "Wind-down reminder scheduled on this iPhone." : "Wind-down reminder turned off."
    }

    private func update(_ change: (inout PreferencesSnapshot) -> Void) {
        preferences.update(change)
        Task { await schedule() }
    }

    private func schedule() async {
        let goalMet = GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal())).isComplete
        await ReminderScheduler().apply(preferences.snapshot.reminders, goalMetToday: goalMet)
    }
}
