import Foundation

/// Water is always stored in millilitres. Conversion happens only at the
/// edges (display and input), so switching units never alters history.
public enum VolumeUnit: String, CaseIterable, Codable, Sendable {
    case millilitres
    case fluidOunces

    /// US customary fluid ounce, which is what HealthKit's `.fluidOunceUS()` uses.
    public static let millilitresPerFluidOunce = 29.5735295625

    public func fromMillilitres(_ ml: Double) -> Double {
        switch self {
        case .millilitres: ml
        case .fluidOunces: ml / Self.millilitresPerFluidOunce
        }
    }

    public func toMillilitres(_ value: Double) -> Double {
        switch self {
        case .millilitres: value
        case .fluidOunces: value * Self.millilitresPerFluidOunce
        }
    }

    public var symbol: String {
        switch self {
        case .millilitres: "ml"
        case .fluidOunces: "fl oz"
        }
    }

    /// Quick-add sizes that feel natural in each unit, rather than converted
    /// metric values like "8.45 fl oz".
    public var defaultServingsInMillilitres: [Double] {
        switch self {
        case .millilitres: [150, 250, 350, 500]
        case .fluidOunces: [6, 8, 12, 16].map { $0 * Self.millilitresPerFluidOunce }
        }
    }
}

public enum DistanceUnit: String, CaseIterable, Codable, Sendable {
    case kilometres, miles

    public static let metresPerMile = 1_609.344

    public func fromMetres(_ metres: Double) -> Double {
        switch self {
        case .kilometres: metres / 1_000
        case .miles: metres / Self.metresPerMile
        }
    }

    public var symbol: String {
        switch self {
        case .kilometres: "km"
        case .miles: "mi"
        }
    }
}
