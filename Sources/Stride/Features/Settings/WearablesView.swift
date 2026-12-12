import SwiftUI

/// Explains Stride's watch support and the no-cost Apple Health import path
/// for other wearable brands. Stride does not claim direct pairing with them.
struct WearablesView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                intro
                connectionCard(
                    symbol: "applewatch",
                    tint: theme.activity,
                    title: "Apple Watch",
                    badge: "Stride app + complications",
                    detail: "Use Stride's Watch app for your steps, water and walk timer, with progress on supported watch faces."
                )
                connectionCard(
                    symbol: "heart.text.square.fill",
                    tint: theme.recovery,
                    title: "Other watches, rings and bands",
                    badge: "Connect through Apple Health",
                    detail: "If the brand's iPhone app writes supported metrics to Apple Health, Stride can read them after you grant access. Sync and available data depend on the device and its companion app."
                )
                steps
                Button {
                    if let url = URL(string: "x-apple-health://") { openURL(url) }
                } label: {
                    Label("Open Apple Health", systemImage: "heart.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.activity)
                Text("Stride reads Apple Health data on this iPhone. It does not need a separate wearable account or cloud connector.")
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }
            .padding(Space.l)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery]) }
        .navigationTitle("Wearables")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(theme.activity)
                .symbolRenderingMode(.hierarchical)
            Text("Your data, working together")
                .font(Typography.sectionTitle)
            Text("Stride uses Apple Health as the shared connection for compatible wearables on iPhone.")
                .font(Typography.body)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, Space.s)
    }

    private func connectionCard(symbol: String, tint: Color, title: String, badge: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.m) {
                Image(systemName: symbol)
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 48, height: 48)
                    .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(Typography.cardTitle)
                    Text(badge)
                        .font(Typography.caption.weight(.semibold))
                        .foregroundStyle(tint)
                }
                Spacer(minLength: 0)
            }
            Text(detail)
                .font(Typography.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(tint.opacity(0.15), lineWidth: 1)
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Set it up once")
                .font(Typography.cardTitle)
            step(1, "Pair and sync your wearable in the brand's iPhone app.")
            step(2, "In that app, turn on sharing to Apple Health for the metrics you want.")
            step(3, "In Apple Health, allow Stride to read those categories. Open Stride after the first sync.")
            Text("If a metric is missing, check the brand app's sync and Apple Health's Data Sources & Access. Some brands sync only after their app is opened, and Apple Health may prioritize another source.")
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Text(number.formatted())
                .font(Typography.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(theme.activity, in: Circle())
            Text(text)
                .font(Typography.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
