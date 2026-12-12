import SwiftUI
import UniformTypeIdentifiers
import ProjectGoKit

private struct StrideBackup: Codable {
    let formatVersion: Int
    let createdAt: Date
    let preferences: PreferencesSnapshot
    let water: [WaterRecord]
    let plans: [WalkingPlanRecord]
}

struct LocalBackupView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(HydrationStore.self) private var hydration
    @Environment(PlanStore.self) private var plans
    @State private var backupURL: URL?
    @State private var importing = false
    @State private var confirmRestore = false
    @State private var pendingBackup: StrideBackup?
    @State private var message: String?

    var body: some View {
        Form {
            Section {
                Button {
                    createBackup()
                } label: {
                    Label("Create local backup", systemImage: "square.and.arrow.up")
                }
                if let backupURL {
                    ShareLink(item: backupURL, preview: SharePreview("Stride backup", image: Image(systemName: "externaldrive"))) {
                        Label("Share backup file…", systemImage: "shareplay")
                    }
                }
                Button {
                    importing = true
                } label: {
                    Label("Restore from backup…", systemImage: "square.and.arrow.down")
                }
            } footer: {
                Text("The backup contains Stride settings, water entries, and walking plans. Step, sleep, and heart data stay in Apple Health and are not copied into this file.")
            }

            if let message {
                Section("Status") {
                    Text(message).font(Typography.caption)
                }
            }
        }
        .navigationTitle("Backup and restore")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                readBackup(from: url)
            case .failure(let error):
                message = "Couldn't open that backup: \(error.localizedDescription)"
            }
        }
        .confirmationDialog("Restore this backup?", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("Replace Stride data", role: .destructive) { restoreBackup() }
        } message: {
            Text("This replaces the current Stride settings, water log, and walking plans with the selected backup.")
        }
    }

    private func createBackup() {
        do {
            let backup = StrideBackup(
                formatVersion: 1,
                createdAt: .now,
                preferences: preferences.snapshot,
                water: hydration.backupRecords,
                plans: plans.plans
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(backup)
            let url = FileManager.default.temporaryDirectory.appending(path: "Stride-Backup-\(Int(Date.now.timeIntervalSince1970)).json")
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            backupURL = url
            message = "Backup created on this device. Use Share backup file to save a copy somewhere safe."
            Haptics.celebrate()
        } catch {
            message = "Couldn't create a backup: \(error.localizedDescription)"
            Haptics.warning()
        }
    }

    private func readBackup(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let backup = try decoder.decode(StrideBackup.self, from: data)
            guard backup.formatVersion == 1 else {
                message = "This backup version isn't supported by this version of Stride."
                return
            }
            pendingBackup = backup
            confirmRestore = true
        } catch {
            message = "That file isn't a valid Stride backup."
        }
    }

    private func restoreBackup() {
        guard let backup = pendingBackup else { return }
        preferences.update { $0 = backup.preferences }
        hydration.restore(backup.water)
        plans.restore(backup.plans)
        pendingBackup = nil
        message = "Backup restored on this device."
        Haptics.celebrate()
    }
}
