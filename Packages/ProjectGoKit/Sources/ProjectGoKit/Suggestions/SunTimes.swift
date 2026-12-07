import Foundation

/// Sunrise and sunset from latitude and longitude, worked out on the device
/// with the standard sunrise equation. No network, no weather service, and
/// accurate to a minute or two, which is plenty for "the hour before sunset".
public enum SunTimes {
    public struct Result: Equatable, Sendable {
        public let sunrise: Date
        public let sunset: Date
    }

    /// Nil during polar day or polar night, when the sun doesn't cross the
    /// horizon at all.
    public static func compute(latitude: Double, longitude: Double, day: DayKey, calendar: Calendar = .current) -> Result? {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude),
              let noon = calendar.date(byAdding: .hour, value: 12, to: day.startDate(in: calendar)) else { return nil }

        let julianDate = noon.timeIntervalSince1970 / 86_400 + 2_440_587.5
        let n = (julianDate - 2_451_545.0 + 0.0008).rounded()
        let meanSolarNoon = n - longitude / 360
        let anomaly = (357.5291 + 0.98560028 * meanSolarNoon).truncatingRemainder(dividingBy: 360)
        let m = radians(anomaly)
        let centre = 1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m)
        let eclipticLongitude = radians((anomaly + centre + 180 + 102.9372).truncatingRemainder(dividingBy: 360))
        let transit = 2_451_545.0 + meanSolarNoon + 0.0053 * sin(m) - 0.0069 * sin(2 * eclipticLongitude)
        let declination = asin(sin(eclipticLongitude) * sin(radians(23.4397)))

        let phi = radians(latitude)
        let cosHourAngle = (sin(radians(-0.833)) - sin(phi) * sin(declination)) / (cos(phi) * cos(declination))
        guard (-1...1).contains(cosHourAngle) else { return nil }
        let hourAngle = degrees(acos(cosHourAngle))

        return Result(
            sunrise: date(fromJulian: transit - hourAngle / 360),
            sunset: date(fromJulian: transit + hourAngle / 360)
        )
    }

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    private static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
    private static func date(fromJulian julian: Double) -> Date {
        Date(timeIntervalSince1970: (julian - 2_440_587.5) * 86_400)
    }
}
