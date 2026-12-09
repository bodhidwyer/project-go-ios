import SwiftUI
import ProjectGoKit

/// Words for the scores. Kept together so the tone stays consistent.
enum ScoreCopy {
    static func sleepCaption(_ value: Int?) -> String {
        guard let value else { return "No data" }
        return switch value {
        case 85...: "Optimal"
        case 70..<85: "Good"
        case 50..<70: "Fair"
        default: "Poor"
        }
    }

    static func recoveryCaption(_ state: RecoveryScore.Calibration) -> String {
        switch state {
        case .noData: "No data"
        case .learning(let days): "Learning \(days)/\(RecoveryScore.minimumBaselineDays)"
        case .ready(let score):
            switch score.value {
            case 67...: "High"
            case 34..<67: "Moderate"
            default: "Low"
            }
        }
    }

    /// Recovery caption for a past day, where the calibration state of
    /// that morning isn't kept.
    static func recoveryCaption(value: Int?) -> String {
        guard let value else { return "No data" }
        return switch value {
        case 67...: "High"
        case 34..<67: "Moderate"
        default: "Low"
        }
    }

    static func strainCaption(_ value: Int?) -> String {
        guard let value else { return "No data" }
        return switch value {
        case 85...: "All out"
        case 60..<85: "High"
        case 30..<60: "Moderate"
        default: "Light"
        }
    }

    struct Brief {
        let title: String
        let body: String
    }

    static func brief(_ brief: DailyBrief, recovery: Int?, learningDays: Int) -> Brief {
        let range = recovery.map(DailyBrief.targetStrain(recovery:))
        let target = range.map { "\($0.lowerBound) to \($0.upperBound)%" } ?? ""
        switch brief {
        case .push:
            return Brief(title: "Well recovered",
                         body: "Your body bounced back overnight, so a hard session should go well today. Aim for a strain of \(target).")
        case .steady:
            return Brief(title: "A normal day",
                         body: "Recovery is close to your usual. Moderate effort suits today, around \(target) strain.")
        case .easy:
            return Brief(title: "Take it easy",
                         body: "Recovery is low this morning. Keep strain near \(target), drink some water and get to bed a little earlier.")
        case .enoughForToday:
            return Brief(title: "That's plenty for today",
                         body: "You've already gone past the strain your recovery suggested. Rest, eat well and let tonight's sleep do the work.")
        case .learning:
            return Brief(title: "Getting to know you",
                         body: "Recovery compares each morning with your own normal, so it needs \(RecoveryScore.minimumBaselineDays) mornings of Apple Watch heart data first. \(learningDays) so far.")
        case .stepsOnly:
            return Brief(title: "Steps and water for now",
                         body: "Wear an Apple Watch to bed to unlock sleep, recovery and strain. Everything else works without it.")
        }
    }

    static func briefSymbol(_ brief: DailyBrief) -> String {
        switch brief {
        case .push: "bolt.fill"
        case .steady: "figure.walk"
        case .easy: "leaf.fill"
        case .enoughForToday: "moon.zzz.fill"
        case .learning: "hourglass"
        case .stepsOnly: "applewatch"
        }
    }

    static func briefTint(_ brief: DailyBrief, theme: Theme) -> Color {
        switch brief {
        case .push: theme.recovery
        case .steady: theme.activity
        case .easy, .enoughForToday: theme.sleep
        case .learning, .stepsOnly: theme.secondaryText
        }
    }

    /// "7h 12m", "8h" or "45m".
    static func duration(_ interval: TimeInterval) -> String {
        let minutes = Int((interval / 60).rounded())
        guard minutes >= 60 else { return "\(minutes)m" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }
}
