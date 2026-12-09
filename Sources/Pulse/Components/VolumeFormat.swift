import Foundation
import ProjectGoKit

enum VolumeFormat {
    /// "250 ml", "1.2 L", "8 fl oz". Litres kick in at 1,000 ml so big
    /// numbers stay short.
    static func short(_ millilitres: Double, _ unit: VolumeUnit) -> String {
        switch unit {
        case .millilitres:
            if millilitres >= 1_000 {
                return "\((millilitres / 1_000).formatted(.number.precision(.fractionLength(0...1)))) L"
            }
            return "\(Int(millilitres.rounded())) ml"
        case .fluidOunces:
            let ounces = unit.fromMillilitres(millilitres)
            return "\(ounces.formatted(.number.precision(.fractionLength(0)))) fl oz"
        }
    }

    static func spoken(_ millilitres: Double, _ unit: VolumeUnit) -> String {
        switch unit {
        case .millilitres: "\(Int(millilitres.rounded())) millilitres"
        case .fluidOunces: "\(Int(unit.fromMillilitres(millilitres).rounded())) fluid ounces"
        }
    }
}
