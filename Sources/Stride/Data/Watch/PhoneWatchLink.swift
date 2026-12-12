import Foundation
import WatchConnectivity

/// Sends goals, display settings and today's three scores to the Watch
/// app. Both devices read steps and water from Apple Health themselves; the
/// scores are worked out on the iPhone, so they come across ready-made,
/// straight between the paired devices.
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

    /// iOS can suspend a background refresh moments after it publishes.
    /// If the session is still activating then, the queued settings would
    /// wait for the next launch, so give activation a few seconds and send
    /// whatever is queued once it's done.
    func waitUntilSent(timeout: Duration) async {
        guard WCSession.isSupported() else { return }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while WCSession.default.activationState != .activated, clock.now < deadline {
            try? await Task.sleep(for: .milliseconds(200))
        }
        if let queued = lock.withLock({ pending }) {
            send(queued)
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
