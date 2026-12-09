# PROJECT GO

A native iPhone app for walking, water, sleep and recovery, built on Apple Health. Every feature is free: no accounts, ads or subscriptions.

## Put it on your iPhone (Windows 11 + WSL, no Mac)

The repo is a standard Swift package, so [xtool](https://github.com/xtool-org/xtool) can build it on Linux and install it over USB.

### Every time

1. Plug the iPhone in with a cable and unlock it.
2. Open Ubuntu and run `~/run.sh`.

`run.sh` shares the iPhone with WSL through usbipd, starts usbmuxd, pulls the latest code and runs `xtool dev`, which builds the app, installs it and opens it. If it can't reach Windows from WSL, it prints the PowerShell commands to attach the phone by hand:

```powershell
usbipd list                          # admin PowerShell; note the Apple device's BUSID
usbipd bind --busid <BUSID>          # admin, first time only
usbipd attach --wsl --busid <BUSID>  # normal PowerShell
```

### First time only

In Ubuntu:

```bash
git clone -b feature/xtool https://github.com/bodhidwyer/project-go-ios.git ~/ProjectGo
ln -sf ~/ProjectGo/run.sh ~/run.sh
~/run.sh
```

The first run checks each of these and tells you what to do when one is missing:

| Needs | How run.sh handles it |
|---|---|
| Swift 6.4 (swiftly) and its Ubuntu libraries | Installs the libraries with apt; sudo asks for your Ubuntu password |
| usbmuxd, so Linux can talk to the iPhone | Installs and starts it with apt and sudo |
| xtool 1.20.1 or newer | Prints the update command if it's older |
| The iOS SDK from Xcode 27.1 | Download Xcode 27.1's `.xip` from [Apple](https://developer.apple.com/download/all/?q=Xcode) into your Windows Downloads folder first. run.sh finds it and runs `xtool sdk install`. Leave about 30 GB free. |
| The iPhone shared with WSL | Runs `usbipd bind` once; Windows asks for admin rights |
| Your Apple ID in xtool | Runs `xtool auth login`. Choose **Password**; a free Apple ID works |

And on the iPhone:

1. Tap **Trust** when it asks about this computer.
2. Turn on **Developer Mode**: Settings > Privacy & Security > Developer Mode, then restart.
3. After the first install, trust your Apple ID: Settings > General > VPN & Device Management.

Options: `~/run.sh --release` for a faster Release build (it drops the sample-data switch), `--check` to run the checks without building, `--no-pull` to skip updating the code.

### Good to know

- With a free Apple ID the app stops opening after 7 days. Run `~/run.sh` again to renew it. Free IDs also allow 3 sideloaded apps at a time.
- xtool adds a prefix to the bundle ID (for example `XTL-1234.dev.projectgo.app`) so free accounts don't clash.
- This build is the iPhone app only. The Apple Watch app and the widgets still need Xcode, so GitHub Actions builds those.
- Live weather needs WeatherKit, which only the paid developer program includes. Walk suggestions use sunset times instead.
- Siri and Shortcuts actions need a metadata step that only Xcode runs, so they don't appear in this build.

## Layout

```
ProjectGo/
├── Package.swift            Swift package: one library product, ProjectGo (the app)
├── xtool.yml                bundle ID, Info.plist, entitlements and icon for xtool
├── Info.plist               display name, Health and location usage text, URL scheme
├── ProjectGo.entitlements   com.apple.developer.healthkit
├── run.sh                   attach the iPhone, build and install
├── Sources/ProjectGo/       the app: @main in ProjectGoApp.swift
│   ├── Data/HealthKit/      Apple Health access (HealthKitService.swift)
│   ├── Data/Persistence/    water log and walking plans as JSON files
│   ├── DesignSystem/        theme, type, motion, Liquid Glass
│   ├── Features/            Today, Sleep, Recovery, Strain, Water, Plan, Trends, Coach, Settings
│   └── ...
├── Packages/ProjectGoKit/   scores, goals, streaks and plans (Foundation only, own tests)
├── Resources/               app icon
├── Tests/AppTests/          app tests (Xcode)
├── Watch/, WatchWidgets/, Widgets/   Watch app and widgets (Xcode)
├── project.yml              XcodeGen spec for the Xcode build in CI
└── docs/                    Obsidian vault
```

The minimum is iOS 26, because the app is built on Liquid Glass.

## HealthKit

- Entitlement: `com.apple.developer.healthkit` in `ProjectGo.entitlements`, wired up through `entitlementsPath` in `xtool.yml`.
- Usage text: `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` in `Info.plist`.
- Code: `Sources/ProjectGo/Data/HealthKit/HealthKitService.swift` asks to read steps, distance, energy, floors, water, sleep and heart data, and to write water:

```swift
import HealthKit

let store = HKHealthStore()
let water = HKQuantityType(.dietaryWater)

func requestAccess() async throws {
    guard HKHealthStore.isHealthDataAvailable() else { return }
    try await store.requestAuthorization(
        toShare: [water],                                  // write
        read: [HKQuantityType(.stepCount), water]          // read
    )
}
```

## Building on a Mac

```bash
brew install xcodegen && xcodegen generate && open ProjectGo.xcodeproj
cd Packages/ProjectGoKit && swift test        # domain tests, no simulator
```

From Windows, the **iOS build and test** workflow on GitHub Actions builds the Xcode app, the Watch app and the tests, and builds this package with SwiftPM and with xtool.

## Docs

Open the repo folder in Obsidian and start at `docs/Vault Home.md`. Current state: [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md).
