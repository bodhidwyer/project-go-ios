import AppIntents
import StrideShared
import ProjectGoKit

/// Pulls in OpenStrideIntent from the shared framework (see StrideSharedIntents).
struct StrideAppIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [StrideSharedIntents.self] }
}

/// "How many steps have I done?" Answers from Apple Health when it can,
/// otherwise from the app's last update, and says which.
struct StepsTodayIntent: AppIntent {
    static var title: LocalizedStringResource { "Steps Today" }
    static var description: IntentDescription { IntentDescription("Tells you today's step count and how far you are from your goal.") }

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Int> {
        let snapshot = (SharedStore.loadSnapshot() ?? .placeholder).rolled(to: DayKey(.now))
        // Unknown steps end the shortcut with a message rather than handing
        // a made-up 0 to whatever comes next in it.
        guard let steps = await TodayStepsReader.read() ?? snapshot.steps else {
            throw StepsUnavailable()
        }
        let progress = GoalProgress(value: steps, goal: Double(snapshot.stepGoal))
        let count = Int(steps)
        if progress.isComplete {
            return .result(value: count, dialog: "\(count.formatted()) steps. You've hit your goal of \(snapshot.stepGoal.formatted()).")
        }
        return .result(value: count, dialog: "\(count.formatted()) steps so far. \(Int(progress.remaining).formatted()) to go.")
    }
}

/// Siri reads this out, and Shortcuts shows it, when steps can't be read.
struct StepsUnavailable: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource {
        "I can't read your steps right now. Open \(AppConfiguration.productName) and check Apple Health access."
    }
}

struct StreakIntent: AppIntent {
    static var title: LocalizedStringResource { "Step Streak" }
    static var description: IntentDescription { IntentDescription("Tells you how many days in a row you've hit your step goal.") }

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<Int> {
        let snapshot = (SharedStore.loadSnapshot() ?? .placeholder).rolled(to: DayKey(.now))
        switch (snapshot.streak, snapshot.streakAtRisk) {
        case (0, _):
            return .result(value: 0, dialog: "No streak right now. Hit today's goal to start one.")
        case (let days, true):
            return .result(value: days, dialog: "\(days) days. Reach today's goal to keep it going.")
        case (let days, false):
            return .result(value: days, dialog: "\(days) days in a row, including today.")
        }
    }
}

struct StartWalkShortcutIntent: AppIntent {
    static var title: LocalizedStringResource { "Start a Walk" }
    static var description: IntentDescription { "Opens your walking plan so you can start a walk." }
    static var openAppWhenRun: Bool { true }
    func perform() async throws -> some IntentResult {
        .result(opensIntent: OpenURLIntent(AppConfiguration.DeepLink.plan.url))
    }
}

struct TodayFocusIntent: AppIntent {
    static var title: LocalizedStringResource { "Today's Focus" }
    static var description: IntentDescription { "Opens Stride to today's focus card." }
    static var openAppWhenRun: Bool { true }
    func perform() async throws -> some IntentResult {
        .result(opensIntent: OpenURLIntent(AppConfiguration.DeepLink.today.url))
    }
}

struct StrideShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogWaterIntent(),
            phrases: [
                "Log water in \(.applicationName)",
                "Add a drink in \(.applicationName)",
            ],
            shortTitle: "Log Water",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: StepsTodayIntent(),
            phrases: [
                "How many steps in \(.applicationName)",
                "My steps in \(.applicationName)",
            ],
            shortTitle: "Steps Today",
            systemImageName: "figure.walk"
        )
        AppShortcut(
            intent: OpenStrideIntent(),
            phrases: [
                "Open \(.applicationName)",
                "Show my day in \(.applicationName)",
            ],
            shortTitle: "Open Stride",
            systemImageName: "waveform.path.ecg"
        )
        AppShortcut(
            intent: StreakIntent(),
            phrases: [
                "My streak in \(.applicationName)",
            ],
            shortTitle: "Step Streak",
            systemImageName: "flame.fill"
        )
        AppShortcut(
            intent: StartWalkShortcutIntent(),
            phrases: ["Start a walk with \(.applicationName)", "Open my walking plan in \(.applicationName)"],
            shortTitle: "Start a Walk",
            systemImageName: "figure.walk"
        )
        AppShortcut(
            intent: TodayFocusIntent(),
            phrases: ["Show today's focus in \(.applicationName)", "What should I focus on in \(.applicationName)"],
            shortTitle: "Today's Focus",
            systemImageName: "scope"
        )
    }
}
