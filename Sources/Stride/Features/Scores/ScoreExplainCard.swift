import SwiftUI
import ProjectGoKit

/// "Explain this score": Apple Intelligence turns the number and what went
/// into it into a few plain sentences. Written on this iPhone, only when
/// the person asks, and only on iPhones that can run the model. Others
/// already have "How it's worked out" below.
struct ScoreExplainCard: View {
    let kind: ScoreKind
    let value: Int?
    let contributors: [ScoreContributor]
    let extra: String

    @Environment(\.theme) private var theme
    @State private var asked = false

    var body: some View {
        if OnDeviceAI.isReady, value != nil {
            Card {
                VStack(alignment: .leading, spacing: Space.s) {
                    CardTitle(title: "In plain words", symbol: "apple.intelligence", tint: kind.tint(theme))
                    if asked {
                        AIWrittenText(task: task, prompt: prompt)
                    } else {
                        Button {
                            Haptics.tick()
                            asked = true
                        } label: {
                            Label("Explain my \(kind.title.lowercased()) score", systemImage: "sparkles")
                        }
                        .buttonStyle(ChipButtonStyle(tint: kind.tint(theme), isSelected: false))
                    }
                }
            }
        }
    }

    private var task: String {
        "In three or four sentences, explain to the person why their \(kind.title.lowercased()) score is what it is, naming the inputs that helped and the one that held it back most. End with one specific, realistic thing they could do about it. Address them as you."
    }

    private var prompt: String {
        var lines = ["\(kind.title) score: \(value.map(String.init) ?? "none")"]
        for part in contributors {
            lines.append("\(Self.name(part.kind)): \(Int((part.quality * 100).rounded())) out of 100 (weight \(String(format: "%.2f", part.weight)))")
        }
        if !extra.isEmpty { lines.append(extra) }
        return lines.joined(separator: "\n")
    }

    private static func name(_ kind: ScoreContributor.Kind) -> String {
        switch kind {
        case .sleepDuration: "Time asleep against need"
        case .sleepEfficiency: "Sleep efficiency"
        case .restorativeSleep: "Deep and REM share"
        case .sleepConsistency: "Bedtime consistency"
        case .heartRateVariability: "Heart rate variability against usual"
        case .restingHeartRate: "Resting heart rate against usual"
        case .previousSleep: "Last night's sleep"
        }
    }
}
