import Foundation
import CoreLocation
import Observation
import WeatherKit
import ProjectGoKit

/// Sun times and the hourly forecast that make walk suggestions smarter.
/// Everything is optional: with location off, suggestions still work, they
/// just don't claim anything about light or rain.
@MainActor
@Observable
final class WalkConditionsStore {
    enum Status: Equatable {
        case off
        case needsPermission
        case denied
        case ready
        /// Sun times work but the forecast didn't load (offline, or WeatherKit
        /// isn't enabled for this build's signing team).
        case forecastUnavailable
    }

    private(set) var status: Status = .off
    private(set) var sunrise: Date?
    private(set) var sunset: Date?
    private(set) var forecast: [HourForecast] = []
    private(set) var attribution: (logo: URL, legal: URL)?

    private let manager = CLLocationManager()
    private var lastFetch: Date?
    private var lastLocation: CLLocation?

    /// Call when the screen appears or the setting changes.
    func refresh(enabled: Bool) async {
        guard enabled else {
            status = .off
            sunrise = nil
            sunset = nil
            forecast = []
            return
        }
        switch manager.authorizationStatus {
        case .notDetermined:
            status = .needsPermission
            return
        case .denied, .restricted:
            status = .denied
            return
        default:
            break
        }
        if let lastFetch, Date.now.timeIntervalSince(lastFetch) < 30 * 60, status == .ready { return }

        guard let location = await currentLocation() else {
            status = .forecastUnavailable
            return
        }
        lastLocation = location
        let today = DayKey(.now)
        if let sun = SunTimes.compute(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude, day: today) {
            sunrise = sun.sunrise
            sunset = sun.sunset
        } else {
            sunrise = nil
            sunset = nil
        }

        do {
            let hours = try await Self.hourlyForecast(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            forecast = hours
            status = .ready
            lastFetch = .now
            if attribution == nil, let urls = await Self.attributionURLs() {
                attribution = (urls.logo, urls.legal)
            }
        } catch {
            forecast = []
            status = .forecastUnavailable
        }
    }

    /// Asks for When In Use access. The system shows its prompt once.
    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    private func currentLocation() async -> CLLocation? {
        if let cached = manager.location, Date.now.timeIntervalSince(cached.timestamp) < 60 * 60 {
            return cached
        }
        do {
            for try await update in CLLocationUpdate.liveUpdates(.default) {
                if let location = update.location { return location }
            }
        } catch {
            return nil
        }
        return nil
    }

    /// The next 24 hours, mapped to the planner's plain type so the domain
    /// package never depends on WeatherKit.
    nonisolated private static func hourlyForecast(latitude: Double, longitude: Double) async throws -> [HourForecast] {
        let now = Date.now
        let hourly = try await WeatherService.shared.weather(
            for: CLLocation(latitude: latitude, longitude: longitude),
            including: .hourly(startDate: now, endDate: now.addingTimeInterval(24 * 3_600))
        )
        return hourly.forecast.map {
            HourForecast(
                start: $0.date,
                temperatureCelsius: $0.temperature.converted(to: .celsius).value,
                precipitationChance: $0.precipitationChance
            )
        }
    }

    /// Apple requires the Weather mark and a link to its data sources
    /// wherever WeatherKit data appears.
    nonisolated private static func attributionURLs() async -> (logo: URL, legal: URL)? {
        guard let attribution = try? await WeatherService.shared.attribution else { return nil }
        return (attribution.combinedMarkDarkURL, attribution.legalPageURL)
    }
}
