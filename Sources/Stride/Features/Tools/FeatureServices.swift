import Foundation
import Observation

/// Holds one instance of each system feature, typed by its protocol, so
/// screens never create managers themselves and tests can pass fakes.
@MainActor
@Observable
final class FeatureServices {
    let notifications: any NotificationServicing
    let purchases: any PurchaseServicing
    let haptics: any HapticsServicing
    let location: any LocationServicing
    let camera: any CameraServicing
    let photos: any PhotoLibraryServicing
    let biometrics: any BiometricAuthenticating
    let keychain: any KeychainStoring
    let bluetooth: any BluetoothScanning
    let nfc: any NFCReading
    let classifier: any ImageClassifying
    let liveActivity: any LiveActivityControlling
    /// Whether Stride Plus is unlocked, and the paywall sheet.
    let plus: PlusAccess
    /// Walks and their routes from Apple Health (Plus route history).
    let routes: any WalkRouteProviding
    /// Private step challenges with friends (Plus).
    let challenges: ChallengeStore

    init(
        notifications: any NotificationServicing,
        purchases: any PurchaseServicing,
        haptics: any HapticsServicing,
        location: any LocationServicing,
        camera: any CameraServicing,
        photos: any PhotoLibraryServicing,
        biometrics: any BiometricAuthenticating,
        keychain: any KeychainStoring,
        bluetooth: any BluetoothScanning,
        nfc: any NFCReading,
        classifier: any ImageClassifying,
        liveActivity: any LiveActivityControlling,
        routes: any WalkRouteProviding = HealthKitService(),
        challenges: ChallengeStore = ChallengeStore()
    ) {
        self.notifications = notifications
        self.purchases = purchases
        self.haptics = haptics
        self.location = location
        self.camera = camera
        self.photos = photos
        self.biometrics = biometrics
        self.keychain = keychain
        self.bluetooth = bluetooth
        self.nfc = nfc
        self.classifier = classifier
        self.liveActivity = liveActivity
        self.plus = PlusAccess(purchases: purchases)
        self.routes = routes
        self.challenges = challenges
    }

    /// The real implementations.
    static func live() -> FeatureServices {
        FeatureServices(
            notifications: NotificationService.shared,
            purchases: StoreService(),
            haptics: LiveHaptics(),
            location: LocationService(),
            camera: CameraService(),
            photos: PhotoLibraryService(),
            biometrics: BiometricService(),
            keychain: KeychainService(service: "dev.projectgo.stride.secure"),
            bluetooth: BluetoothScanner(),
            nfc: NFCReader(),
            classifier: VisionImageClassifier(),
            liveActivity: LiveActivityService()
        )
    }
}
