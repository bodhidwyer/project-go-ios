import Foundation

/// Every capability and entitlement Stride uses, what it's for, and where
/// it's declared. Tools > Capabilities shows this list in the app, and the
/// README repeats it for App Store Connect.
///
/// Bundle IDs (the team comes from the signing step, not from code):
///   app     dev.projectgo.stride
///   widget  dev.projectgo.stride.widgets
///   share   dev.projectgo.stride.share
enum Capability: String, CaseIterable, Identifiable, Sendable {
    case healthKit
    case pushNotifications
    case appGroups
    case inAppPurchase
    case nfcTagReading
    case weatherKit
    case backgroundModes
    case location
    case camera
    case photoLibrary
    case faceID
    case keychain
    case bluetooth
    case appIntents
    case liveActivities
    case widget
    case shareExtension
    case coreML
    case arKit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .healthKit: "HealthKit"
        case .pushNotifications: "Push Notifications (APNs)"
        case .appGroups: "App Groups"
        case .inAppPurchase: "In-App Purchase (StoreKit 2)"
        case .nfcTagReading: "NFC Tag Reading"
        case .weatherKit: "WeatherKit"
        case .backgroundModes: "Background Modes"
        case .location: "Location (When In Use, optional Always)"
        case .camera: "Camera"
        case .photoLibrary: "Photo Library"
        case .faceID: "Face ID / Touch ID"
        case .keychain: "Keychain"
        case .bluetooth: "Bluetooth LE"
        case .appIntents: "App Intents / Siri Shortcuts"
        case .liveActivities: "Live Activities"
        case .widget: "Widget"
        case .shareExtension: "Share Extension"
        case .coreML: "Core ML / Vision"
        case .arKit: "ARKit"
        }
    }

    /// What Stride uses it for.
    var purpose: String {
        switch self {
        case .healthKit: "Reads steps, sleep, heart and water; saves the water you log."
        case .pushNotifications: "Registers with APNs at launch and shows a test notification."
        case .appGroups: "Shares today's numbers with the widget and receives items from the share extension."
        case .inAppPurchase: "Sells Stride Plus: monthly, yearly or lifetime."
        case .nfcTagReading: "Reads NDEF tags and shows their payload."
        case .weatherKit: "Hourly forecast for walk suggestions."
        case .backgroundModes: "A recorded walk keeps its route, spoken splits and workout running with the phone locked; widgets refresh in the background."
        case .location: "Shows where you are on the map and finds sunset times."
        case .camera: "Takes a photo and saves it to Photos."
        case .photoLibrary: "Browse and pick photos, and save new ones."
        case .faceID: "Locks the private section in Settings and the vault in Tools."
        case .keychain: "Stores the coach API key and the vault note on this device."
        case .bluetooth: "Lists nearby Bluetooth LE devices."
        case .appIntents: "Siri and Shortcuts: log water, steps today, streak, open Stride."
        case .liveActivities: "Shows a walk on the Lock Screen and in the Dynamic Island."
        case .widget: "A small Home Screen widget with today's steps and water."
        case .shareExtension: "Share text, links and images from other apps into Stride."
        case .coreML: "Classifies what's in a photo, on device."
        case .arKit: "Places a 3D object on a surface, from Tools."
        }
    }

    /// Where it's switched on: an entitlement key, an Info.plist key, or nothing.
    var declaration: String {
        switch self {
        case .healthKit: "Entitlement com.apple.developer.healthkit + NSHealthShare/UpdateUsageDescription"
        case .pushNotifications: "Entitlement aps-environment (development / production)"
        case .appGroups: "Entitlement com.apple.security.application-groups (app, widget, share)"
        case .inAppPurchase: "No entitlement; capability on the App ID + product in App Store Connect"
        case .nfcTagReading: "Entitlement com.apple.developer.nfc.readersession.formats + NFCReaderUsageDescription"
        case .weatherKit: "Entitlement com.apple.developer.weatherkit"
        case .backgroundModes: "Info.plist UIBackgroundModes: audio, fetch, location, workout-processing"
        case .location: "NSLocationWhenInUseUsageDescription, NSLocationAlwaysAndWhenInUseUsageDescription"
        case .camera: "NSCameraUsageDescription"
        case .photoLibrary: "NSPhotoLibraryUsageDescription, NSPhotoLibraryAddUsageDescription"
        case .faceID: "NSFaceIDUsageDescription"
        case .keychain: "No entitlement (default access group)"
        case .bluetooth: "NSBluetoothAlwaysUsageDescription"
        case .appIntents: "No entitlement; AppShortcutsProvider in the app"
        case .liveActivities: "Info.plist NSSupportsLiveActivities"
        case .widget: "Widget extension (StrideWidgets) with App Groups"
        case .shareExtension: "Share extension (StrideShare) with App Groups"
        case .coreML: "No entitlement"
        case .arKit: "NSCameraUsageDescription"
        }
    }

    /// True when it only works once the app is signed with your paid team
    /// and the capability is enabled on the App ID (not with a free Apple ID).
    var needsPaidTeam: Bool {
        switch self {
        case .pushNotifications, .inAppPurchase, .nfcTagReading, .weatherKit: true
        default: false
        }
    }
}
