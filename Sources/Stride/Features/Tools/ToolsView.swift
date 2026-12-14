import StrideShared
import SwiftUI

/// The Tools tab: every device feature Stride uses, one tap away.
struct ToolsView: View {
    @Environment(FeatureServices.self) private var services

    var body: some View {
        NavigationStack {
            List {
                Section {
                    StrideWordmark(size: 34)
                        .padding(.vertical, 4)
                }

                Section("Walk") {
                    RecordWalkRow()
                    NavigationLink { LocationView() } label: { ToolRow("Map and location", "location.fill", .blue) }
                    NavigationLink { LiveActivityView() } label: { ToolRow("Live Activity", "platter.filled.top.iphone", .green) }
                }

                Section("Camera and photos") {
                    NavigationLink { CameraView() } label: { ToolRow("Camera", "camera.fill", .gray) }
                    NavigationLink { PhotosView() } label: { ToolRow("Photo library", "photo.on.rectangle", .orange) }
                    NavigationLink { ClassifierView() } label: { ToolRow("What's in this photo?", "sparkle.magnifyingglass", .purple) }
                    NavigationLink { ARPlacementScreen() } label: { ToolRow("Place things in AR", "arkit", .pink) }
                }

                Section("Nearby") {
                    NavigationLink { BluetoothView() } label: { ToolRow("Bluetooth devices", "dot.radiowaves.left.and.right", .indigo) }
                    NavigationLink { NFCView() } label: { ToolRow("Read an NFC tag", "wave.3.right", .teal) }
                }

                Section("App") {
                    NavigationLink { NotificationsView() } label: { ToolRow("Notifications", "bell.badge.fill", .red) }
                    NavigationLink { SharedInboxView() } label: { ToolRow("Shared with Stride", "square.and.arrow.down.fill", .cyan) }
                    NavigationLink { StoreView() } label: { ToolRow("Stride Plus", "sparkles", .purple) }
                    NavigationLink { CapabilitiesView() } label: { ToolRow("Capabilities", "checklist", .secondary) }
                }
            }
            .navigationTitle("Tools")
        }
    }
}

private struct ToolRow: View {
    let title: String
    let symbol: String
    let tint: Color

    init(_ title: String, _ symbol: String, _ tint: Color) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
    }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
                .font(.system(.footnote, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }
}

/// Start, update and end the walk Live Activity.
struct LiveActivityView: View {
    @Environment(FeatureServices.self) private var services
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(Preferences.self) private var preferences
    @State private var error: String?

    private var live: any LiveActivityControlling { services.liveActivity }

    private var steps: Int { Int(activity.todaySteps ?? 0) }
    private var goal: Int { preferences.stepGoal(on: activity.today) }
    private var water: Int { Int(hydration.total(on: activity.today)) }

    var body: some View {
        List {
            Section {
                LabeledContent("Steps today", value: steps.formatted())
                LabeledContent("Goal", value: goal.formatted())
                LabeledContent("Water", value: "\(water) ml")
            }
            Section {
                if live.isRunning {
                    Button("Update with latest numbers") {
                        services.haptics.impact(.light)
                        Task { await live.update(steps: steps, stepGoal: goal, waterMillilitres: water) }
                    }
                    Button("End Live Activity", role: .destructive) {
                        services.haptics.impact(.medium)
                        Task { await live.end() }
                    }
                } else {
                    Button("Start walk Live Activity") {
                        services.haptics.impact(.medium)
                        Task {
                            do {
                                try await live.start(steps: steps, stepGoal: goal, waterMillilitres: water)
                                error = nil
                                services.haptics.notify(.success)
                            } catch {
                                self.error = error.localizedDescription
                                services.haptics.notify(.error)
                            }
                        }
                    }
                    .disabled(!live.isEnabled)
                }
                if let error { Text(error).font(.app(.footnote)).foregroundStyle(.secondary) }
            } footer: {
                Text(live.isEnabled
                     ? "Shows your walk on the Lock Screen and in the Dynamic Island."
                     : "Live Activities are off for Stride. Turn them on in Settings > Stride.")
            }
        }
        .navigationTitle("Live Activity")
    }
}

/// Items shared into Stride from other apps with the share extension.
struct SharedInboxView: View {
    @State private var items: [SharedInboxItem] = []

    var body: some View {
        List {
            if items.isEmpty {
                ContentUnavailableView("Nothing shared yet", systemImage: "square.and.arrow.down", description: Text("In Safari, Photos or Notes, tap Share and choose Stride."))
            }
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.text).lineLimit(4)
                    Text(item.receivedAt, style: .relative).font(.app(.caption)).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Shared with Stride")
        .toolbar {
            if !items.isEmpty {
                Button("Clear") {
                    SharedInbox.clear()
                    items = []
                }
            }
        }
        .onAppear { items = SharedInbox.load() }
    }
}

/// The capability list from Capabilities.swift.
struct CapabilitiesView: View {
    var body: some View {
        List(Capability.allCases) { capability in
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(capability.title).font(.app(.headline))
                    if capability.needsPaidTeam {
                        Text("Paid team")
                            .font(.app(.caption2, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.orange.opacity(0.2), in: Capsule())
                    }
                }
                Text(capability.purpose).font(.app(.subheadline))
                Text(capability.declaration).font(.app(.caption)).foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
        .navigationTitle("Capabilities")
    }
}
