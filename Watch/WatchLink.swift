import Foundation
import WatchConnectivity

/// Receives goal and display settings from the iPhone. Only the latest
/// application context matters, so there's no queue to manage.
final class WatchLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    /// Set once, before `activate()`, and only read afterwards.
    var onSettings: (@Sendable (Data) -> Void)?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// The newest settings the iPhone has sent. When watchOS wakes the app
    /// in the background the session may still be activating or holding
    /// undelivered content, so wait up to `timeout` for it to settle.
    func latestSettings(timeout: Duration) async -> Data? {
        guard WCSession.isSupported() else { return nil }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while WCSession.default.activationState != .activated || WCSession.default.hasContentPending,
              clock.now < deadline {
            try? await Task.sleep(for: .milliseconds(200))
        }
        return WCSession.default.receivedApplicationContext[WatchSettings.contextKey] as? Data
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let data = session.receivedApplicationContext[WatchSettings.contextKey] as? Data {
            onSettings?(data)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext[WatchSettings.contextKey] as? Data {
            onSettings?(data)
        }
    }
}
