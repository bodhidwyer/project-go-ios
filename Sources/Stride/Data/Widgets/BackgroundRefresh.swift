import BackgroundTasks
import Foundation
import ProjectGoKit
import UIKit

/// Keeps widgets and the Watch current while Stride is closed. Two things
/// wake it: a background app refresh, about hourly in the day and first
/// thing in the morning after a late night, and Apple Health saving new
/// sleep. Each run reads Health, works out the scores and publishes them
/// the same way the open app does.
@MainActor
enum BackgroundRefresh {
    /// Also listed under `BGTaskSchedulerPermittedIdentifiers` in
    /// Info.plist; iOS refuses requests for any identifier not listed there.
    static let taskID = "dev.projectgo.stride.refresh"

    private static var model: AppModel?
    private static var services: FeatureServices?
    private static var isRunning = false

    /// Called from the app's `init`, before HealthKit can deliver anything.
    static func start(model: AppModel, services: FeatureServices) {
        self.model = model
        self.services = services
        guard !model.isSampleData else { return }
        HealthUpdates.shared.observeSleep {
            await BackgroundRefresh.run()
        }
    }

    /// Asks iOS for the next refresh. A new request replaces the one
    /// already waiting, so calling this often is harmless.
    static func schedule(now: Date = .now) {
        guard let model, !model.isSampleData else { return }
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = RefreshSchedule.earliestBegin(after: now, calendar: .current)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            // Background App Refresh is switched off, or this is the
            // simulator. Widgets still update whenever the app is opened.
        }
    }

    /// The scheduled refresh. The next one is booked first, so the chain
    /// carries on even if iOS cuts this run short.
    static func handleScheduledRefresh() async {
        schedule()
        await run()
    }

    /// Reads Health and publishes the results. It only runs in the
    /// background: while the app is open or opening, `RootView` keeps
    /// everything current itself, and HealthKit's first callback at every
    /// launch would otherwise read Health twice.
    static func run() async {
        guard let model, let services, !isRunning, !model.isSampleData else { return }
        guard UIApplication.shared.applicationState == .background else { return }
        // Apple Health is locked along with the phone. Reading it then
        // returns nothing, which would blank the widgets, so skip this run.
        guard UIApplication.shared.isProtectedDataAvailable else { return }
        let stores = model.stores
        let preferences = stores.preferences.snapshot
        guard preferences.hasCompletedOnboarding else { return }

        isRunning = true
        defer { isRunning = false }

        // StoreKit answers a moment after launch. Without this a cold
        // background launch would tell widgets that Plus is locked.
        await services.purchases.refreshEntitlements()
        await stores.activity.refresh()
        guard stores.activity.state == .loaded, !Task.isCancelled else { return }
        await stores.scores.refresh(sleepNeed: preferences.sleepNeedHours * 3_600, birthYear: preferences.birthYear)
        guard !Task.isCancelled else { return }

        WidgetBridge.publish(WidgetBridge.snapshot(
            preferences: stores.preferences,
            activity: stores.activity,
            hydration: stores.hydration,
            plans: stores.plans,
            scores: stores.scores,
            isPlus: services.plus.isUnlocked
        ))
        await PhoneWatchLink.shared.waitUntilSent(timeout: .seconds(3))
    }
}
