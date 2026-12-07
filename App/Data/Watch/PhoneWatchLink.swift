import Foundation
import WatchConnectivity

/// Sends goals and display settings to the Watch app. Nothing health-related
/// travels this way: both devices read steps and water from Apple Health.
final class PhoneWatchLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = PhoneWatchLink()

    private let lock = NSLock()
    private var pending: WatchSettings?
    private var lastSent: WatchSettings?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ settings: WatchSettings) {
        lock.lock()
        defer { lock.unlock() }
        guard settings != lastSent else { return }
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
            pending = settings
            return
        }
        guard WCSession.default.isPaired, WCSession.default.isWatchAppInstalled,
              let data = try? JSONEncoder().encode(settings) else { return }
        do {
            try WCSession.default.updateApplicationContext([WatchSettings.contextKey: data])
            lastSent = settings
            pending = nil
        } catch {
            pending = settings
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        lock.lock()
        let queued = pending
        lock.unlock()
        if let queued { send(queued) }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Switching to a different Watch: reactivate so the new one gets settings.
        WCSession.default.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        lock.lock()
        lastSent = nil
        lock.unlock()
    }
}
