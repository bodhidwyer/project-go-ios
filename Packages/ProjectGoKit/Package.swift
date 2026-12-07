// swift-tools-version: 6.0
import PackageDescription

// Pure domain logic shared by the iPhone app, the widgets and the Watch app.
// Foundation only, no UIKit/SwiftUI/HealthKit, so every rule here can be
// unit tested on any Mac (or Linux) without a simulator.
let package = Package(
    name: "ProjectGoKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [
        .library(name: "ProjectGoKit", targets: ["ProjectGoKit"])
    ],
    targets: [
        .target(name: "ProjectGoKit"),
        .testTarget(name: "ProjectGoKitTests", dependencies: ["ProjectGoKit"])
    ]
)
