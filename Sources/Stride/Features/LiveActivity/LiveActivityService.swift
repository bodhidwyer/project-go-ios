import ActivityKit
import Foundation
import Observation
import StrideShared

/// Starts, updates and ends the walk Live Activity (Lock Screen and
/// Dynamic Island). The widget extension draws it.
@MainActor
protocol LiveActivityControlling: AnyObject {
    var isEnabled: Bool { get }
    var isRunning: Bool { get }
    func start(steps: Int, stepGoal: Int, waterMillilitres: Int) async throws
    func update(steps: Int, stepGoal: Int, waterMillilitres: Int) async
    func end() async
}

@MainActor
@Observable
final class LiveActivityService: LiveActivityControlling {
    private(set) var isRunning = !Activity<StrideActivityAttributes>.activities.isEmpty

    /// False when the person turned Live Activities off for Stride.
    var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    func start(steps: Int, stepGoal: Int, waterMillilitres: Int) async throws {
        await end()
        let state = StrideActivityAttributes.ContentState(steps: steps, stepGoal: stepGoal, waterMillilitres: waterMillilitres, startedAt: .now)
        _ = try Activity.request(
            attributes: StrideActivityAttributes(title: "Walk"),
            content: ActivityContent(state: state, staleDate: .now.addingTimeInterval(4 * 3_600))
        )
        isRunning = true
    }

    func update(steps: Int, stepGoal: Int, waterMillilitres: Int) async {
        // Looked up fresh each time rather than stored, so no Activity value
        // is shared across actors.
        guard let current = Activity<StrideActivityAttributes>.activities.first else {
            isRunning = false
            return
        }
        var state = current.content.state
        state.steps = steps
        state.stepGoal = stepGoal
        state.waterMillilitres = waterMillilitres
        await current.update(ActivityContent(state: state, staleDate: .now.addingTimeInterval(4 * 3_600)))
    }

    func end() async {
        for running in Activity<StrideActivityAttributes>.activities {
            await running.end(nil, dismissalPolicy: .immediate)
        }
        isRunning = false
    }
}
