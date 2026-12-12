import StrideShared
import XCTest
@testable import Stride

/// Each feature sits behind a protocol, so screens and logic can be tested
/// with fakes like these instead of real hardware.
@MainActor
final class FakeHaptics: HapticsServicing {
    var impacts: [HapticImpact] = []
    var notices: [HapticNotice] = []
    func impact(_ style: HapticImpact) { impacts.append(style) }
    func notify(_ notice: HapticNotice) { notices.append(notice) }
    func selection() {}
}

final class FakeKeychain: KeychainStoring, @unchecked Sendable {
    private var values: [String: String] = [:]
    func string(for key: String) -> String? { values[key] }
    func set(_ value: String, for key: String) -> Bool { values[key] = value; return true }
    func remove(_ key: String) { values[key] = nil }
}

final class FeatureFakesTests: XCTestCase {
    func testKeychainFakeRoundTrips() {
        let keychain = FakeKeychain()
        XCTAssertNil(keychain.string(for: "note"))
        XCTAssertTrue(keychain.set("hello", for: "note"))
        XCTAssertEqual(keychain.string(for: "note"), "hello")
        keychain.remove("note")
        XCTAssertNil(keychain.string(for: "note"))
    }

    @MainActor
    func testHapticsFakeRecords() {
        let haptics = FakeHaptics()
        haptics.impact(.medium)
        haptics.notify(.success)
        XCTAssertEqual(haptics.impacts, [.medium])
        XCTAssertEqual(haptics.notices, [.success])
    }

    func testEveryCapabilityIsDocumented() {
        for capability in Capability.allCases {
            XCTAssertFalse(capability.purpose.isEmpty, capability.rawValue)
            XCTAssertFalse(capability.declaration.isEmpty, capability.rawValue)
        }
    }

    func testWidgetStateFraction() {
        let state = StrideWidgetState(steps: 4_000, stepGoal: 8_000, waterMillilitres: 0, waterGoal: 2_000, streak: 0, updatedAt: .now)
        XCTAssertEqual(state.stepFraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(StrideWidgetState.empty.stepFraction, 0)
    }
}
