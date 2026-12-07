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
