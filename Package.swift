// swift-tools-version: 6.0
import PackageDescription

// Pulse as a plain Swift package. xtool (from WSL, see README and run.sh)
// turns the "Pulse" library product into Pulse.app and the two extension
// products into Pulse.app/PlugIns/*.appex, using xtool.yml for bundle IDs,
// Info.plists, entitlements, the icon and loose resources.
//
//   xtool dev                                   build, install and run (debug)
//   xtool dev build --configuration release --ipa   App Store .ipa
//
// The Watch app and the Xcode-only widgets still build from project.yml on
// GitHub's Macs. They aren't part of this package.
let package = Package(
    name: "Pulse",
    // iOS 26 is the floor: the app is built on Liquid Glass.
    platforms: [.iOS("26.0")],
    products: [
        // xtool: the first product named in xtool.yml (`product: Pulse`) is the app.
        .library(name: "Pulse", targets: ["Pulse"]),
        // App extensions, listed under `extensions:` in xtool.yml.
        .library(name: "PulseWidgets", targets: ["PulseWidgets"]),
        .library(name: "PulseShare", targets: ["PulseShare"]),
    ],
    dependencies: [
        // Scores, goals, streaks and plans. Foundation only, with its own
        // tests that run on any Mac or Linux machine.
        .package(path: "Packages/ProjectGoKit"),
    ],
    targets: [
        // The iPhone app. Features live in Sources/Pulse/Features/<Name>/,
        // each behind a protocol (see Features/Tools/FeatureServices.swift).
        .target(
            name: "Pulse",
            dependencies: [
                .product(name: "ProjectGoKit", package: "ProjectGoKit"),
                "PulseShared",
            ]
        ),
        // Code shared by the app and both extensions: App Group IDs, the
        // widget state, the Live Activity attributes, the Open Pulse intent.
        .target(name: "PulseShared"),
        // Home Screen widget + walk Live Activity (Dynamic Island).
        .target(name: "PulseWidgets", dependencies: ["PulseShared"]),
        // Share extension: receive text, links and images from other apps.
        .target(name: "PulseShare", dependencies: ["PulseShared"]),
        // Protocol-level tests with fakes. Run on a Mac (`swift test` needs
        // UIKit), or through Xcode from project.yml.
        .testTarget(name: "PulseTests", dependencies: ["Pulse", "PulseShared"]),
    ]
)
