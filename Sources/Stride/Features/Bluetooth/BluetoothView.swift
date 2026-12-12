import CoreBluetooth
import SwiftUI

struct BluetoothView: View {
    @Environment(FeatureServices.self) private var services

    private var scanner: any BluetoothScanning { services.bluetooth }

    var body: some View {
        List {
            Section {
                LabeledContent("Bluetooth", value: stateText)
                Button(scanner.isScanning ? "Stop scanning" : "Scan for devices") {
                    services.haptics.impact(.light)
                    scanner.isScanning ? scanner.stopScan() : scanner.startScan()
                }
            } footer: {
                Text("Stride only lists devices it can hear. It never connects to or pairs with them.")
            }

            Section("Nearby (\(scanner.devices.count))") {
                if scanner.devices.isEmpty {
                    Text(scanner.isScanning ? "Listening..." : "Nothing yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(scanner.devices) { device in
                    HStack {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .foregroundStyle(.tint)
                        VStack(alignment: .leading) {
                            Text(device.name)
                            Text(device.id.uuidString.prefix(8) + "...")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(device.rssi) dBm")
                            .font(.app(.caption).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Bluetooth")
        .onDisappear { scanner.stopScan() }
    }

    private var stateText: String {
        switch scanner.state {
        case .poweredOn: "On"
        case .poweredOff: "Off"
        case .unauthorized: "Not allowed"
        case .unsupported: "Not supported"
        case .resetting: "Resetting"
        case .unknown: "Not checked yet"
        @unknown default: "Unknown"
        }
    }
}
