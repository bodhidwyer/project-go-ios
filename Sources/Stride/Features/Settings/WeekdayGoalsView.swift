import SwiftUI
import ProjectGoKit

/// Optional weekday targets and lower targets for planned recovery days.
struct WeekdayGoalsView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(\.theme) private var theme

    private let weekdays = Calendar.current.weekdaySymbols

    var body: some View {
        Form {
            ForEach(0..<7, id: \.self) { index in
                let customGoal = preferences.snapshot.weeklyStepGoals.indices.contains(index)
                    ? preferences.snapshot.weeklyStepGoals[index]
                    : nil
                let isRecoveryDay = preferences.snapshot.recoveryDayWeekdays.contains(index)
                Section(weekdays[index]) {
                    Toggle("Recovery day", isOn: recoveryBinding(index))
                    Toggle("Custom goal", isOn: customGoalBinding(index))
                    if customGoal != nil && !isRecoveryDay {
                        Stepper(value: goalBinding(index), in: GoalLimits.steps, step: GoalLimits.stepIncrement) {
                            LabeledContent("Steps", value: goalBinding(index).wrappedValue.formatted())
                        }
                    }
                    if isRecoveryDay {
                        Stepper(value: recoveryGoalBinding, in: GoalLimits.steps, step: GoalLimits.stepIncrement) {
                            LabeledContent("Recovery target", value: preferences.snapshot.recoveryDayStepGoal.formatted())
                        }
                    }
                }
            }
            Text("Weekdays follow your dated goal unless you set an override. Recovery days use the lower target you choose. Past dates keep the goals they were given.")
                .font(Typography.caption)
                .foregroundStyle(.secondary)
        }
        .scrollContentBackground(.hidden)
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery]) }
        .navigationTitle("Goals by weekday")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func customGoalBinding(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { preferences.snapshot.weeklyStepGoals.indices.contains(index) && preferences.snapshot.weeklyStepGoals[index] != nil },
            set: { enabled in
                preferences.update { snapshot in
                    while snapshot.weeklyStepGoals.count < 7 { snapshot.weeklyStepGoals.append(nil) }
                    snapshot.weeklyStepGoals[index] = enabled ? preferences.stepGoal() : nil
                }
            }
        )
    }

    private func goalBinding(_ index: Int) -> Binding<Int> {
        Binding(
            get: {
                guard preferences.snapshot.weeklyStepGoals.indices.contains(index),
                      let value = preferences.snapshot.weeklyStepGoals[index] else { return preferences.stepGoal() }
                return value
            },
            set: { value in
                preferences.update { snapshot in
                    while snapshot.weeklyStepGoals.count < 7 { snapshot.weeklyStepGoals.append(nil) }
                    snapshot.weeklyStepGoals[index] = GoalLimits.clampSteps(value)
                }
                Haptics.tick()
            }
        )
    }

    private func recoveryBinding(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { preferences.snapshot.recoveryDayWeekdays.contains(index) },
            set: { enabled in
                preferences.update { snapshot in
                    snapshot.recoveryDayWeekdays.removeAll { $0 == index }
                    if enabled { snapshot.recoveryDayWeekdays.append(index) }
                }
                Haptics.tick()
            }
        )
    }

    private var recoveryGoalBinding: Binding<Int> {
        Binding(
            get: { preferences.snapshot.recoveryDayStepGoal },
            set: { value in preferences.update { $0.recoveryDayStepGoal = GoalLimits.clampSteps(value) } }
        )
    }
}
