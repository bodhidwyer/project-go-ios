// swift-tools-version: 6.0
import PackageDescription

// Stride as a plain Swift package. xtool (from WSL, see README and run.sh)
// turns the "Stride" library product into Stride.app and the two extension
// products into Stride.app/PlugIns/*.appex, using xtool.yml for bundle IDs,
// Info.plists, entitlements, the icon and loose resources.
//
//   xtool dev                                   build, install and run (debug)
//   xtool dev build --configuration release --ipa   App Store .ipa
//
// The Watch app and the Xcode-only widgets still build from project.yml on
// GitHub's Macs. They aren't part of this package.
let package = Package(
    name: "Stride",
    // iOS 26 is the floor: the app is built on Liquid Glass.
    platforms: [.iOS("26.0")],
    products: [
        // xtool: the first product named in xtool.yml (`product: Stride`) is the app.
        .library(name: "Stride", targets: ["Stride"]),
        // App extensions, listed under `extensions:` in xtool.yml.
        .library(name: "StrideWidgets", targets: ["StrideWidgets"]),
        .library(name: "StrideShare", targets: ["StrideShare"]),
    ],
    dependencies: [
        // Scores, goals, streaks and plans. Foundation only, with its own
        // tests that run on any Mac or Linux machine.
        .package(path: "Packages/ProjectGoKit"),
    ],
    targets: [
        // The iPhone app. Features live in Sources/Stride/Features/<Name>/,
        // each behind a protocol (see Features/Tools/FeatureServices.swift).
        .target(
            name: "Stride",
            dependencies: [
                .product(name: "ProjectGoKit", package: "ProjectGoKit"),
                "StrideShared",
            ]
        ),
        // Code shared by the app and both extensions: App Group IDs, the
        // widget state, the Live Activity attributes, the Open Stride intent.
        .target(name: "StrideShared"),
        // Home Screen widget + walk Live Activity (Dynamic Island).
        .target(name: "StrideWidgets", dependencies: ["StrideShared"]),
        // Share extension: receive text, links and images from other apps.
        .target(name: "StrideShare", dependencies: ["StrideShared"]),
        // Protocol-level tests with fakes. Run on a Mac (`swift test` needs
        // UIKit), or through Xcode from project.yml.
        .testTarget(name: "StrideTests", dependencies: ["Stride", "StrideShared"]),
    ]
)
