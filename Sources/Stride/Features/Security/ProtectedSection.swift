import SwiftUI

/// A Settings section that stays locked until Face ID / Touch ID passes.
/// Inside: a private note stored in the Keychain.
struct ProtectedSettingsSection: View {
    @Environment(FeatureServices.self) private var services
    @Environment(\.scenePhase) private var scenePhase
    @State private var unlocked = false
    @State private var note = ""

    private static let noteKey = "vault.note"

    var body: some View {
        Section {
            if unlocked {
                TextField("Private note", text: $note, axis: .vertical)
                    .lineLimit(3...8)
                Button("Save to Keychain") {
                    let saved = services.keychain.set(note, for: Self.noteKey)
                    services.haptics.notify(saved ? .success : .error)
                }
                Button("Lock", role: .destructive) { lock() }
            } else {
                Button {
                    Task { await unlock() }
                } label: {
                    Label("Unlock with \(services.biometrics.methodName)", systemImage: "lock.fill")
                }
            }
        } header: {
            Text("Private")
        } footer: {
            Text("Stored in this iPhone's Keychain only. Locks again when you leave the app.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { lock() }
        }
    }

    private func unlock() async {
        let ok = await services.biometrics.authenticate(reason: "Unlock your private Stride settings.")
        services.haptics.notify(ok ? .success : .error)
        guard ok else { return }
        note = services.keychain.string(for: Self.noteKey) ?? ""
        withAnimation { unlocked = true }
    }

    private func lock() {
        note = ""
        withAnimation { unlocked = false }
    }
}
