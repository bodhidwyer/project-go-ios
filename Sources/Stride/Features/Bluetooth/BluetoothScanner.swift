@preconcurrency import CoreBluetooth
import Foundation
import Observation

struct DiscoveredDevice: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var rssi: Int
    var lastSeen: Date
}

/// Lists nearby Bluetooth LE devices. Scans only; never connects or pairs.
@MainActor
protocol BluetoothScanning: AnyObject {
    var state: CBManagerState { get }
    var isScanning: Bool { get }
    var devices: [DiscoveredDevice] { get }
    func startScan()
    func stopScan()
}

@MainActor
@Observable
final class BluetoothScanner: NSObject, BluetoothScanning {
    private(set) var state: CBManagerState = .unknown
    private(set) var isScanning = false
    private(set) var devices: [DiscoveredDevice] = []

    /// Created on first use, because creating it shows the permission prompt.
    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var wantsScan = false

    func startScan() {
        wantsScan = true
        if let central {
            if central.state == .poweredOn { begin(central) }
        } else {
            // nil queue: callbacks on the main queue.
            central = CBCentralManager(delegate: self, queue: nil)
        }
    }

    func stopScan() {
        wantsScan = false
        central?.stopScan()
        isScanning = false
    }

    private func begin(_ central: CBCentralManager) {
        devices = []
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        isScanning = true
    }
}

extension BluetoothScanner: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let newState = central.state
        MainActor.assumeIsolated {
            state = newState
            if newState == .poweredOn, wantsScan { begin(central) }
            if newState != .poweredOn { isScanning = false }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let id = peripheral.identifier
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "Unnamed device"
        let strength = RSSI.intValue
        MainActor.assumeIsolated {
            let device = DiscoveredDevice(id: id, name: name, rssi: strength, lastSeen: .now)
            if let index = devices.firstIndex(where: { $0.id == id }) {
                devices[index] = device
            } else {
                devices.append(device)
            }
            devices.sort { $0.rssi > $1.rssi }
        }
    }
}
