import Foundation
import LocalAuthentication
import Security

/// Face ID / Touch ID, falling back to the device passcode.
@MainActor
protocol BiometricAuthenticating: AnyObject {
    /// "Face ID", "Touch ID", "Optic ID" or "Passcode".
    var methodName: String { get }
    func authenticate(reason: String) async -> Bool
}

@MainActor
final class BiometricService: BiometricAuthenticating {
    var methodName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return false }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}

/// Small secrets kept in the Keychain, on this device only.
protocol KeychainStoring: Sendable {
    func string(for key: String) -> String?
    @discardableResult func set(_ value: String, for key: String) -> Bool
    func remove(_ key: String)
}

struct KeychainService: KeychainStoring {
    let service: String

    private func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
    }

    func string(for key: String) -> String? {
        var q = query(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    func set(_ value: String, for key: String) -> Bool {
        remove(key)
        var q = query(key)
        q[kSecValueData as String] = Data(value.utf8)
        // Never leaves this device, not even in backups.
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    func remove(_ key: String) {
        SecItemDelete(query(key) as CFDictionary)
    }
}
