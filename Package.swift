// swift-tools-version: 6.0
import PackageDescription

// PROJECT GO as a plain Swift package, so xtool can build the iPhone app and
// install it from Linux or WSL with no Xcode. xtool turns the one library
// product below into ProjectGo.app. xtool.yml, next to this file, adds the
// bundle ID, the Info.plist keys, the HealthKit entitlement and the icon.
//
// The Watch app, the widgets and the app tests still build with Xcode from
// project.yml (GitHub Actions does that). They aren't part of this package.
let package = Package(
    name: "ProjectGo",
    // iOS 26 is the floor because the app is built on Liquid Glass.
    platforms: [.iOS("26.0")],
    products: [
        .library(name: "ProjectGo", targets: ["ProjectGo"]),
    ],
    dependencies: [
        // Scores, goals, streaks and plans. Foundation only, with its own
        // tests that run on any Mac or Linux machine.
        .package(path: "Packages/ProjectGoKit"),
    ],
    targets: [
        .target(
            name: "ProjectGo",
            dependencies: [.product(name: "ProjectGoKit", package: "ProjectGoKit")]
        ),
    ]
)
