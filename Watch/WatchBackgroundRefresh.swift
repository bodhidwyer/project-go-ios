import Foundation
import ProjectGoKit
import WatchKit

/// Brings the iPhone's latest scores to the watch face while the Watch app
/// is closed. watchOS runs these refreshes a few times an hour at most, and
/// only while one of Stride's complications is on the face.
@MainActor
enum WatchBackgroundRefresh {
    /// Sent as the refresh's user info; SwiftUI hands the refresh to the
    /// `.backgroundTask(.appRefresh(taskID))` with the same string.
    static let taskID = "dev.projectgo.stride.watch.refresh"

    private static var model: WatchModel?

    /// Called from the app's `init`, which also runs for background launches.
    static func start(model: WatchModel) {
        self.model = model
        schedule()
    }

    /// Asks watchOS for the next refresh, hourly in the day and first thing
    /// in the morning after a late night. A new request replaces the old one.
    static func schedule(now: Date = .now) {
        let date = RefreshSchedule.earliestBegin(after: now, calendar: .current)
        WKApplication.shared().scheduleBackgroundRefresh(withPreferredDate: date, userInfo: taskID as NSString, scheduledCompletion: ignoreResult)
    }

    /// The scheduled refresh: book the next one, then apply what arrived.
    static func handleScheduledRefresh() async {
        schedule()
        await model?.refreshInBackground()
    }

    /// watchOS woke the app to hand over something from the iPhone.
    static func receive() async {
        await model?.refreshInBackground()
    }

    /// Made outside the main actor, because watchOS may call it from any thread.
    private nonisolated static let ignoreResult: @Sendable ((any Error)?) -> Void = { _ in }
}
