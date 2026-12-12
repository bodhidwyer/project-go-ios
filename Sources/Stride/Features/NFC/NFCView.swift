import SwiftUI

struct NFCView: View {
    @Environment(FeatureServices.self) private var services

    private var reader: any NFCReading { services.nfc }

    var body: some View {
        List {
            Section {
                Button {
                    services.haptics.impact(.medium)
                    reader.scan()
                } label: {
                    Label("Scan a tag", systemImage: "wave.3.right")
                }
                .disabled(!reader.isAvailable)
                if let message = reader.message {
                    Text(message).font(.app(.footnote)).foregroundStyle(.secondary)
                }
            } footer: {
                Text(reader.isAvailable
                     ? "Reads NDEF tags (stickers, cards, posters). Needs the NFC capability on your paid team."
                     : "NFC reading isn't available on this device.")
            }

            if !reader.records.isEmpty {
                Section("Payload") {
                    ForEach(reader.records) { record in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(record.type).font(.app(.caption)).foregroundStyle(.secondary)
                            Text(record.value).textSelection(.enabled)
                        }
                    }
                }
            }
        }
        .navigationTitle("NFC")
        .onChange(of: reader.records.count) { _, count in
            if count > 0 { services.haptics.notify(.success) }
        }
    }
}
