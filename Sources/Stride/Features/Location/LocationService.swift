import CoreLocation
import Foundation
import Observation

/// Where you are, for the map. When In Use by default; Always only if you
/// turn on walk tracking in the background.
@MainActor
protocol LocationServicing: AnyObject {
    var authorization: CLAuthorizationStatus { get }
    var lastLocation: CLLocation? { get }
    var isTrackingInBackground: Bool { get }
    func requestWhenInUse()
    func requestAlways()
    func start()
    func stop()
    func setBackgroundTracking(_ on: Bool)
}

@MainActor
@Observable
final class LocationService: NSObject, LocationServicing {
    private(set) var authorization: CLAuthorizationStatus
    private(set) var lastLocation: CLLocation?
    private(set) var isTrackingInBackground = false

    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        authorization = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 10
    }

    func requestWhenInUse() { manager.requestWhenInUseAuthorization() }
    func requestAlways() { manager.requestAlwaysAuthorization() }
    func start() { manager.startUpdatingLocation() }
    func stop() {
        if !isTrackingInBackground { manager.stopUpdatingLocation() }
    }

    /// Optional background updates during a walk. Needs "Always" access and
    /// the `location` background mode in Info.plist (both are declared).
    func setBackgroundTracking(_ on: Bool) {
        if on && authorization != .authorizedAlways {
            requestAlways()
        }
        let allowed = on && authorization == .authorizedAlways
        manager.allowsBackgroundLocationUpdates = allowed
        manager.showsBackgroundLocationIndicator = allowed
        manager.pausesLocationUpdatesAutomatically = !allowed
        isTrackingInBackground = allowed
        if allowed { manager.startUpdatingLocation() }
    }
}

// The manager was created on the main thread, so iOS calls back there.
extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            authorization = status
            if status == .authorizedWhenInUse || status == .authorizedAlways { start() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        MainActor.assumeIsolated { lastLocation = latest }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
