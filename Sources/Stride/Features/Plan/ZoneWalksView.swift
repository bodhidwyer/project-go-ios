import ProjectGoKit
import SwiftUI

/// Stride Plus: heart-rate zone walks. The walk itself runs on Apple Watch;
/// this page shows your five zones and how to start one. The zones are the
/// ones the strain score uses, and the Watch gets the same numbers.
struct ZoneWalksView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    private var zones: HeartRateZones? {
        guard scores.hasLoaded else { return nil }
        return HeartRateZones(
            resting: scores.restingHeartRate(on: DayKey(.now)).rounded(),
            maximum: scores.maxHeartRate.rounded()
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s) {
                if !services.plus.isUnlocked {
                    PlusLockedCard(feature: .zoneWalks)
                } else {
                    howItWorks.entrance(0)
                    GroupLabel(title: "Your zones")
                    if let zones {
                        zoneTable(zones).entrance(1)
                        Text(footnote(zones))
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                            .padding(.horizontal, Space.xs)
                            .entrance(2)
                    } else {
                        Card {
                            Text("Your zones appear once Stride can read heart rate from Apple Health. Until then the Watch uses an estimate.")
                                .font(Typography.label)
                                .foregroundStyle(theme.secondaryText)
                        }
                    }
                }
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.strain, theme.recovery, theme.activity]) }
        .navigationTitle("Zone walks")
    }

    private var howItWorks: some View {
        Card {
            VStack(alignment: .leading, spacing: Space.s) {
                CardTitle(title: "On your Apple Watch", symbol: "applewatch", tint: theme.strain)
                Text("Open Stride on your Watch and scroll down to Zone walk. Pick a zone, tap Start and walk.")
                    .font(Typography.body)
                    .foregroundStyle(theme.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: Space.xs) {
                    cue("arrow.up.circle", "An upward tap means pick up the pace.")
                    cue("arrow.down.circle", "A downward tap means ease off.")
                    cue("checkmark.circle", "Another tap tells you you're back in the zone.")
                }
                Text("Taps come after 20 seconds out of the zone, so a hill or a crossing doesn't set them off. The first three minutes are a warm-up with no nudges to speed up. When you finish, the walk saves to Apple Health as a workout.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cue(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(Typography.label)
        } icon: {
            Image(systemName: symbol).foregroundStyle(theme.strain)
        }
    }

    private func zoneTable(_ zones: HeartRateZones) -> some View {
        Card {
            VStack(spacing: Space.s) {
                ForEach(Array(HeartRateZones.zoneNumbers), id: \.self) { zone in
                    let range = zones.displayRange(of: zone)
                    HStack(spacing: Space.s) {
                        Text("\(zone)")
                            .font(Typography.metricSmall)
                            .foregroundStyle(theme.onAccent)
                            .frame(width: 34, height: 34)
                            .background(theme.strain.opacity(0.35 + 0.13 * Double(zone)), in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Zone \(zone) · \(HeartRateZones.name(of: zone))")
                                .font(Typography.label.weight(.semibold))
                                .foregroundStyle(theme.primaryText)
                            Text(advice(for: zone))
                                .font(Typography.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                        Spacer(minLength: Space.xs)
                        Text("\(range.lowerBound)–\(range.upperBound)")
                            .font(Typography.label.weight(.semibold).monospacedDigit())
                            .foregroundStyle(theme.primaryText)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue("\(range.lowerBound) to \(range.upperBound) beats per minute")
                }
            }
        }
    }

    private func advice(for zone: Int) -> String {
        switch zone {
        case 1: "Warm-ups and easy strolls"
        case 2: "Long walks you could chat through"
        case 3: "A brisk walk, talking in short sentences"
        case 4: "Hills and fast stretches"
        default: "Short bursts only"
        }
    }

    private func footnote(_ zones: HeartRateZones) -> String {
        let base = "Beats per minute, from a resting heart rate of \(Int(zones.resting)) and a maximum of \(Int(zones.maximum)). They're the same zones your strain score uses."
        guard scores.maxHeartRateIsGuess else { return base }
        return base + " The maximum is an estimate. Add your birth year in Settings, or your date of birth in Apple Health, to make it fit you."
    }
}
