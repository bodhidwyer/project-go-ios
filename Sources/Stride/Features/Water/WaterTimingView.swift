import SwiftUI
import ProjectGoKit

struct WaterTimingView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(\.theme) private var theme
    @State private var day = DayKey(.now)
    private var entries: [HydrationEntry] { hydration.entries(on: day).sorted { $0.date < $1.date } }
    private var total: Double { hydration.total(on: day) }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.m) {
                Card {
                    HStack {
                        Button { day = day.adding(days: -1) } label: { Image(systemName: "chevron.left") }
                            .accessibilityLabel("Previous day")
                        Spacer()
                        VStack(spacing: 2) {
                            Text(day == DayKey(.now) ? "Today" : day.startDate().formatted(.dateTime.weekday(.wide)))
                                .font(Typography.sectionTitle)
                            Text(day.startDate().formatted(.dateTime.day().month(.wide)))
                                .font(Typography.caption)
                                .foregroundStyle(theme.secondaryText)
                        }
                        Spacer()
                        Button { day = min(DayKey(.now), day.adding(days: 1)) } label: { Image(systemName: "chevron.right") }
                            .disabled(day >= DayKey(.now))
                            .accessibilityLabel("Next day")
                    }
                    HStack(spacing: Space.m) {
                        Metric(value: VolumeFormat.short(total, preferences.snapshot.volumeUnit), unit: nil, label: "Logged")
                        Metric(value: VolumeFormat.short(preferences.waterGoal(on: day), preferences.snapshot.volumeUnit), unit: nil, label: "Goal")
                        Metric(value: "\(entries.count)", unit: nil, label: "Drinks")
                    }
                    .padding(.top, Space.m)
                }

                Card {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text("When you drank").font(Typography.sectionTitle)
                        if entries.isEmpty {
                            Text("There are no water entries for this day.")
                                .font(Typography.label)
                                .foregroundStyle(theme.secondaryText)
                        } else {
                            ForEach(WaterTimeBucket.allCases, id: \.self) { bucket in
                                let amount = entries.filter { bucket.contains($0.date) }.reduce(0) { $0 + $1.millilitres }
                                if amount > 0 {
                                    VStack(alignment: .leading, spacing: Space.xs) {
                                        HStack {
                                            Text(bucket.title).font(Typography.label)
                                            Spacer()
                                            Text(VolumeFormat.short(amount, preferences.snapshot.volumeUnit))
                                                .font(Typography.label.weight(.semibold))
                                        }
                                        ProgressCapsule(fraction: total > 0 ? amount / total : 0, tint: theme.hydration, height: 6)
                                        HStack(spacing: Space.xs) {
                                            ForEach(entries.filter { bucket.contains($0.date) }) { entry in
                                                Text(entry.date.formatted(.dateTime.hour().minute()))
                                                    .font(Typography.caption)
                                                    .foregroundStyle(theme.secondaryText)
                                            }
                                        }
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                    }
                }
                Text("This view uses only the water entries saved on this device and in Apple Health.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.tertiaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Space.m)
            .padding(.bottom, Space.xl)
        }
        .background { AmbientBackdrop(tints: [theme.hydration, theme.recovery]) }
        .navigationTitle("Hydration timing")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private enum WaterTimeBucket: CaseIterable {
    case overnight, morning, afternoon, evening
    var title: String {
        return switch self {
        case .overnight: "Overnight · 12–5"
        case .morning: "Morning · 6–11"
        case .afternoon: "Afternoon · 12–5"
        case .evening: "Evening · 6–11"
        }
    }
    func contains(_ date: Date) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return switch self {
        case .overnight: hour < 6
        case .morning: (6..<12).contains(hour)
        case .afternoon: (12..<18).contains(hour)
        case .evening: hour >= 18
        }
    }
}
