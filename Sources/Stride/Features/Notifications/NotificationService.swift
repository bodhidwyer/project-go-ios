import Foundation
import Observation
import UIKit
import UserNotifications

/// Notification permission, APNs registration and a test notification.
@MainActor
protocol NotificationServicing: AnyObject {
    var status: UNAuthorizationStatus { get }
    /// The APNs device token as hex, once iOS has handed one over.
    var deviceToken: String? { get }
    var registrationError: String? { get }
    func refreshStatus() async
    @discardableResult func requestAuthorization() async -> Bool
    func registerForRemoteNotifications()
    func scheduleTestNotification(after seconds: TimeInterval) async throws
}

@MainActor
@Observable
final class NotificationService: NotificationServicing {
    /// Shared so the app delegate can hand over the device token.
    static let shared = NotificationService()

    private(set) var status: UNAuthorizationStatus = .notDetermined
    private(set) var deviceToken: String?
    private(set) var registrationError: String?

    func refreshStatus() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshStatus()
        if granted { registerForRemoteNotifications() }
        return granted
    }

    /// Asks iOS for an APNs token. This never shows a prompt.
    /// REQUIRES A PAID TEAM: needs the aps-environment entitlement and the
    /// Push Notifications capability on the App ID. Without them iOS calls
    /// didFailToRegister and `registrationError` explains why.
    func registerForRemoteNotifications() {
        UIApplication.shared.registerForRemoteNotifications()
    }

    func didRegister(token: Data) {
        deviceToken = token.map { String(format: "%02x", $0) }.joined()
        registrationError = nil
    }

    func didFailToRegister(_ error: Error) {
        registrationError = error.localizedDescription
    }

    /// A local notification that looks like a push, to check permission
    /// and banners without a server.
    func scheduleTestNotification(after seconds: TimeInterval) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Stride"
        content.body = "Notifications are working. Time for a short walk?"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
        let request = UNNotificationRequest(identifier: "stride.test.\(UUID().uuidString)", content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }
}

/// App delegate for the parts SwiftUI has no hook for: APNs tokens and
/// showing banners while the app is open.
final class StrideAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // Register on every launch, as Apple recommends; tokens can change.
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        NotificationService.shared.didRegister(token: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        NotificationService.shared.didFailToRegister(error)
    }

    // Notification callbacks arrive off the main actor; keep them
    // nonisolated so Swift 6 doesn't trap (see the launch-crash fix).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
