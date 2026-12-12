import SwiftUI
import UserNotifications

struct NotificationsView: View {
    @Environment(FeatureServices.self) private var services
    @State private var message: String?

    private var notifications: any NotificationServicing { services.notifications }

    var body: some View {
        List {
            Section {
                LabeledContent("Permission", value: statusText)
                Button("Allow notifications") {
                    Task {
                        let granted = await notifications.requestAuthorization()
                        services.haptics.notify(granted ? .success : .warning)
                    }
                }
                .disabled(notifications.status == .authorized)
            } footer: {
                Text("Stride asks once. You can change it later in Settings > Notifications > Stride.")
            }

            Section {
                Button("Send a test notification in 5 seconds") {
                    Task {
                        do {
                            try await notifications.scheduleTestNotification(after: 5)
                            services.haptics.impact(.medium)
                            message = "Scheduled. Lock the phone or stay here to see it."
                        } catch {
                            services.haptics.notify(.error)
                            message = error.localizedDescription
                        }
                    }
                }
                if let message {
                    Text(message).font(.app(.footnote)).foregroundStyle(.secondary)
                }
            }

            Section {
                if let token = notifications.deviceToken {
                    Text(token)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                } else if let error = notifications.registrationError {
                    Text(error).font(.app(.footnote)).foregroundStyle(.secondary)
                } else {
                    Text("Waiting for a token from Apple.").foregroundStyle(.secondary)
                }
                Button("Register again") { notifications.registerForRemoteNotifications() }
            } header: {
                Text("APNs device token")
            } footer: {
                Text("Remote push needs the Push Notifications capability and the aps-environment entitlement, which only work once the app is signed with your paid team.")
            }
        }
        .navigationTitle("Notifications")
        .task { await notifications.refreshStatus() }
    }

    private var statusText: String {
        switch notifications.status {
        case .authorized: "Allowed"
        case .denied: "Off"
        case .provisional: "Quiet"
        case .ephemeral: "Temporary"
        case .notDetermined: "Not asked yet"
        @unknown default: "Unknown"
        }
    }
}
