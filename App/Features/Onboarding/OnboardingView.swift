import SwiftUI
import ProjectGoKit

/// Three short steps. Permissions are asked for on the step that explains
/// them, and every step can be skipped.
struct OnboardingView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.theme) private var theme

    @State private var page = 0
    @State private var steps = GoalLimits.defaultSteps
    @State private var water = GoalLimits.defaultWaterMillilitres

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack {
                Text("\(page + 1) of 3").font(Typography.caption).foregroundStyle(theme.canvasSecondaryText)
                Spacer()
                Button("Skip") { finish() }
                    .font(Typography.label)
                    .foregroundStyle(theme.canvasSecondaryText)
            }
            Spacer(minLength: 0)
            Group {
                switch page {
                case 0: welcome
                case 1: goals
                default: health
                }
            }
            .transition(.opacity)
            Spacer(minLength: 0)
            Button(page == 2 ? "Start walking" : "Continue") {
                if page == 2 { finish() } else { withAnimation(Motion.swap) { page += 1 } }
            }
            .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
        }
        .padding(Space.page)
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
        .foregroundStyle(theme.canvasText)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Walk more.\nDrink water.")
                .font(Typography.hero(52))
                .minimumScaleFactor(0.6)
            Text("Two small habits, tracked without the clutter. Everything is free and stays on your phone.")
                .font(.title3)
                .foregroundStyle(theme.canvasSecondaryText)
        }
    }

    private var goals: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("Set your goals").font(Typography.hero(40)).minimumScaleFactor(0.6)
            goalRow(title: "Steps a day", value: steps.formatted()) {
                Stepper("", value: $steps, in: GoalLimits.steps, step: GoalLimits.stepIncrement).labelsHidden()
            }
            goalRow(title: "Water a day", value: VolumeFormat.short(water, preferences.snapshot.volumeUnit)) {
                Stepper("", value: $water, in: GoalLimits.waterMillilitres, step: GoalLimits.waterIncrementMillilitres).labelsHidden()
            }
            Picker("Units", selection: Binding(get: { preferences.snapshot.volumeUnit }, set: { unit in preferences.update { $0.volumeUnit = unit } })) {
                Text("ml").tag(VolumeUnit.millilitres)
                Text("fl oz").tag(VolumeUnit.fluidOunces)
            }
            .pickerStyle(.segmented)
            Text("8,000 steps is a common, achievable target. You can change both any time.")
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)
        }
    }

    private func goalRow<Control: View>(title: String, value: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title).font(Typography.label).foregroundStyle(theme.canvasSecondaryText)
                Text(value).font(Typography.metric).contentTransition(.numericText())
            }
            Spacer()
            control()
        }
    }

    private var health: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Connect Apple Health").font(Typography.hero(40)).minimumScaleFactor(0.6)
            Text("Your iPhone already counts your steps. With access, this app reads steps, distance, energy and floors, and saves the water you log. It never leaves your device.")
                .font(Typography.label)
                .foregroundStyle(theme.canvasSecondaryText)
            Button("Allow access") { Task { await activity.requestAccess() } }
                .buttonStyle(ChipButtonStyle(tint: theme.activity))
                .disabled(activity.access == .requested)
            if activity.access == .requested {
                Label("Done. You can change this in the Health app.", systemImage: "checkmark")
                    .font(Typography.label)
            }
        }
    }

    private func finish() {
        preferences.setStepGoal(steps)
        preferences.setWaterGoal(water)
        preferences.update { $0.hasCompletedOnboarding = true }
    }
}
