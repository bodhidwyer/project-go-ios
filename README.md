# Stride

A native iPhone app for walking, water, sleep and recovery, built on Apple Health. It also uses most of the iPhone's hardware and system features: notifications, purchases, maps, the camera and photos, Face ID, Siri, a widget, a Live Activity, Bluetooth, NFC, on-device machine learning and AR.

- Team: your paid Apple Developer team. The Team ID never goes in this public repo. Phone builds take it from your development profile, `xtool upload` from `xtool auth login`, and the Xcode App Store build from the `APPLE_TEAM_ID` GitHub secret.
- Bundle IDs: `dev.projectgo.stride` (app), `dev.projectgo.stride.widgets` (widget and Live Activity), `dev.projectgo.stride.share` (share extension). The Xcode build adds `dev.projectgo.stride.healthwidgets` (the larger Health widgets), `dev.projectgo.stride.watchkitapp` and `dev.projectgo.stride.watchkitapp.complications`.
- App Group: `group.dev.projectgo.stride`
- Minimum iOS 26 (the app is built on Liquid Glass). Built with the iOS 27.1 SDK.

## Put it on your iPhone (Windows 11 + WSL, no Mac)

The repo is a standard Swift package, so [xtool](https://github.com/xtool-org/xtool) can build it on Linux. `run.sh` then signs it with your team's development profile and installs it over USB.

### Every time

1. Plug the iPhone in with a cable and unlock it.
2. Open Ubuntu and run `~/run.sh`.

`run.sh` pulls the latest code first (and restarts itself if that changed `run.sh`, so a fixed check always gets a chance to run) and reaches the iPhone through Apple's phone service on Windows. Then `xtool dev build` builds the app and both extensions, `tools/xtool/dev_sign.py` signs them with your development profile, and `ideviceinstaller` installs them. Open Stride from the Home Screen afterwards. If Apple Devices isn't open, the script opens it, because that's what starts the service.

Going through Windows needs WSL's mirrored networking, so Ubuntu's `127.0.0.1:27015` is Windows' own. Put this in `C:\Users\<you>\.wslconfig`, then run `wsl --shutdown` in PowerShell and open Ubuntu again:

```ini
[wsl2]
networkingMode=mirrored
```

Without mirrored networking, or with `~/run.sh --usbip`, the script shares the iPhone with WSL through usbipd and starts usbmuxd in Ubuntu. That route can drop the USB link halfway through copying the app: xtool hangs at "Installing to device" or reports a mux error. That's why Windows is the default now (found on 2026-12-12; xtool's Linux install guide suggests the same workaround). If usbipd can't be reached from WSL, the script prints the PowerShell commands to attach the phone by hand:

```powershell
usbipd list                          # admin PowerShell; note the Apple device's BUSID
usbipd bind --busid <BUSID>          # admin, first time only
usbipd attach --wsl --busid <BUSID>  # normal PowerShell
```

Options:

| Command | What it does |
|---|---|
| `~/run.sh` | Debug build, signed with your development profile, installed |
| `~/run.sh --release` | The same with a Release build (no sample-data switch) |
| `~/run.sh --ipa` | App Store `.ipa`, written to `xtool/Stride-AppStore.ipa` (see "App Store from Linux"). No iPhone needed |
| `~/run.sh --check` | Run the checks without building |
| `~/run.sh --no-pull` | Don't update the code first |
| `~/run.sh --usbip` | Share the iPhone with WSL over usbipd instead of going through Windows |
| `~/run.sh --allow-missing-capabilities` | Install even if the development profile lacks a capability (see below) |

### Signing phone builds

Phone builds are signed with your paid team's development profile, so they get every capability in `Stride.entitlements`: HealthKit with background delivery, push, the App Group, NFC tag reading and WeatherKit. xtool's own signing isn't used. Its install step (`xtool dev`, `xtool install`) always registers an `XTL-` App ID, makes a profile of its own and signs the app again, and it has no option to take your profile instead (checked in xtool's source on 2026-12-13). So `run.sh` asks xtool only to build, then signs and installs the app itself.

What `run.sh` needs, once:

1. **The App ID.** In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), open `dev.projectgo.stride` and turn on HealthKit, Push Notifications, App Groups (with `group.dev.projectgo.stride`), NFC Tag Reading and, under App Services, WeatherKit. Turn on App Groups with the same group for `dev.projectgo.stride.widgets` and `dev.projectgo.stride.share`.
2. **Your iPhone** under Devices.
3. **An Apple Development certificate whose private key is on the PC.** Make the key and request in Ubuntu, upload the request under Certificates (+, Apple Development), and download the `.cer` into the project folder:

   ```bash
   openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out ~/stride-dev.key && chmod 600 ~/stride-dev.key
   openssl req -new -key ~/stride-dev.key -subj "/CN=Stride development" -out ~/stride-dev.csr
   ```

4. **Development profiles**, made after steps 1 to 3 (a profile copies the App ID's capabilities when it's generated, so edit and download it again after changing the App ID). One for `dev.projectgo.stride`, with your iPhone and that certificate ticked, saved in the project folder with any name ending in `.mobileprovision`. Profiles for `.widgets` and `.share` add the widgets and the share sheet; without them `run.sh` leaves those two out and says so.
5. **rcodesign**, the same as for the App Store `.ipa` (see "App Store from Linux").

`dev_sign.py` picks the certificate the profile lists (the distribution `.cer` can sit next to it), checks that the profiles are current, come from one team and list the plugged-in iPhone, and embeds each one. If a profile doesn't grant something `Stride.entitlements` asks for, it stops and names it, because iOS would refuse the install anyway (`0xe8008015`). `~/run.sh --allow-missing-capabilities` signs without those instead. Files can live elsewhere: `STRIDE_PROFILES_DIR`, `STRIDE_DEV_CERT` and `STRIDE_DEV_KEY`. If you set `STRIDE_TEAM_ID` in your shell, the profiles must belong to that team. Development profiles last a year; `run.sh` prints the expiry date on every run.

### First time only

In Ubuntu:

```bash
git clone -b feature/stride https://github.com/bodhidwyer/project-go-ios.git ~/ProjectGo/ProjectGo
ln -sf ~/ProjectGo/ProjectGo/run.sh ~/run.sh
~/run.sh
```

The first run checks Swift 6.4, usbmuxd, xtool, the iOS SDK (from Xcode 27.1's `.xip` in your Windows Downloads folder) and the signing files above, installs `ideviceinstaller`, and tells you what to do when something is missing. Phone builds don't need `xtool auth login`; only `xtool upload` does. On the iPhone: tap **Trust**, and turn on **Developer Mode** (Settings > Privacy & Security, then restart).

## Features

Each feature lives in `Sources/Stride/Features/<Name>/` behind a protocol, so screens get it from `FeatureServices` (`Features/Tools/FeatureServices.swift`) and tests can pass fakes (`Tests/StrideTests`).

| Feature | Where in the app | Code | Protocol |
|---|---|---|---|
| Onboarding: welcome, goals, Apple Health, notifications and location | First launch | `Features/Onboarding` | none |
| Tab bar + navigation stacks: Today, Trends, Tools, AR, You, Coach | Everywhere | `Features/Root` | none |
| Dark and light mode | You > Appearance | `DesignSystem/Theme.swift` | none |
| Geist type system with Dynamic Type | App-wide | `DesignSystem/Tokens.swift`, `Resources/Fonts` | none |
| AI coach: on-device Foundation Models with local quick-tip fallback | Coach | `Data/Coach/CoachStore.swift` | none |
| HealthKit (unchanged from before) | Today, Trends | `Data/HealthKit` | `HealthDataProviding` |
| Push notifications: APNs registration at launch, test notification | Tools > Notifications | `Features/Notifications` | `NotificationServicing` |
| In-App Purchase (StoreKit 2): non-consumable `dev.projectgo.stride.supporter` | Tools > Stride Plus | `Features/Store` | `PurchaseServicing` |
| Haptics: impact, notification and selection feedback | Every new screen | `Features/Haptics` | `HapticsServicing` |
| Location + MapKit map, optional background tracking | Tools > Map and location | `Features/Location` | `LocationServicing` |
| Camera (AVFoundation), save to Photos | Tools > Camera | `Features/Camera` | `CameraServicing` |
| Photo library: browse and pick | Tools > Photo library | `Features/Photos` | `PhotoLibraryServicing` |
| Face ID / Touch ID lock on a Settings section | You > Private | `Features/Security` | `BiometricAuthenticating` |
| Keychain storage | You > Private | `Features/Security` | `KeychainStoring` |
| App Intents / Siri: Log Water, Steps Today, Step Streak, Open Stride | Siri, Shortcuts, Spotlight | `Intents`, `Sources/StrideShared/OpenStrideIntent.swift` | none |
| Share extension: share text, links and images into Stride | Share sheet in other apps; Tools > Shared with Stride | `Sources/StrideShare` | none |
| Live Activity: walk on the Lock Screen and in the Dynamic Island | Tools > Live Activity | `Features/LiveActivity`, `Sources/StrideWidgets` | `LiveActivityControlling` |
| Step, Water, and Steps + Sips widgets: small, medium, large, Lock Screen; quick-add water; goal progress, distance, energy, floors and seven-day average | Home Screen, Lock Screen | `Sources/StrideWidgets` | App Group + App Intents |
| Bluetooth LE scan (list only) | Tools > Bluetooth devices | `Features/Bluetooth` | `BluetoothScanning` |
| NFC: read NDEF tags, show the payload | Tools > Read an NFC tag | `Features/NFC` | `NFCReading` |
| Core ML / Vision image classification, on device | Tools > What's in this photo? | `Features/ML` | `ImageClassifying` |
| ARKit + RealityKit: tap to place a 3D object | Tools | `Features/AR` | none |
| Capability list | Tools > Capabilities | `Configuration/Capabilities.swift` | none |

## App Store Connect: capabilities to enable

Enable these on each App ID in Certificates, Identifiers & Profiles. Items marked **paid** don't work with a free Apple ID; the code is there and works once the app is signed with your team. Step-by-step setup for the first upload is in [`docs/engineering/App Store release.md`](docs/engineering/App%20Store%20release.md).

### `dev.projectgo.stride` (the app)

| Capability | Entitlement / key | Paid only |
|---|---|---|
| HealthKit | `com.apple.developer.healthkit`, `com.apple.developer.healthkit.access` | |
| Push Notifications | `aps-environment` (`development` in `Stride.entitlements`, `production` in `Stride.release.entitlements`) | paid |
| App Groups | `com.apple.security.application-groups` = `group.dev.projectgo.stride` | |
| NFC Tag Reading | `com.apple.developer.nfc.readersession.formats` = `NDEF` | paid |
| WeatherKit | `com.apple.developer.weatherkit` (also enable WeatherKit under App Services) | paid |
| In-App Purchase | no entitlement; StoreKit purchase flow is enabled. Create the non-consumable `dev.projectgo.stride.supporter` in App Store Connect > Monetization before release | paid |
| Background Modes | `UIBackgroundModes`: `location`, `remote-notification` (Info.plist) | |
| Live Activities | `NSSupportsLiveActivities` (Info.plist) | |
| Siri / App Intents | none needed | |
| Keychain, Face ID, camera, photos, location, Bluetooth, Core ML, ARKit | usage strings only (Info.plist) | |

### `dev.projectgo.stride.widgets`, `.share`, `.healthwidgets`, `.watchkitapp` and `.watchkitapp.complications`

| Capability | Entitlement |
|---|---|
| App Groups | `com.apple.security.application-groups` = `group.dev.projectgo.stride` |

### Info.plist usage strings

`NSHealthShareUsageDescription`, `NSHealthUpdateUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `NSFaceIDUsageDescription`, `NSBluetoothAlwaysUsageDescription`, `NFCReaderUsageDescription`. `ITSAppUsesNonExemptEncryption` is `false`.

### Privacy

- `PRIVACY.md` is the public-facing privacy policy; Settings > You > About links to it. Health readings and Coach prompts stay on device. Optional forecast requests send coordinates to Apple's WeatherKit. `Resources/Stride/PrivacyInfo.xcprivacy` declares no tracking or data collected by Stride's publisher, and declares the UserDefaults and file-timestamp required-reason APIs.
- Health-related widget snapshots and locally stored water records are excluded from automatic device backups. The Backup and restore screen creates a separate file only when the user asks for it.
- In App Store Connect, complete the privacy questionnaire for the actual release binary and integrated Apple services. See [[docs/engineering/App Store submission pack]] for the categories, data flows and review notes.

## App Store builds

TestFlight and App Store uploads come from GitHub Actions, because only Xcode can sign for distribution, compile the asset catalog icon and process the App Intents metadata. Once the four secrets in the release guide are set:

```bash
gh workflow run ios.yml --ref main -f testflight=true
```

That runs the tests, archives the Xcode build (app, both extensions, the Health widgets and the Watch app), stamps the build number from the run number and uploads it to App Store Connect. Xcode switches push to the production environment itself when it signs for the App Store, so the archive uses the same `Stride.entitlements` as everything else. The API key is written to the runner's temp folder only for that job and deleted at the end.

That's the most complete route: it's the only one with the Watch app, the Health widgets and Siri's App Intents metadata.

### App Store from Linux

`~/run.sh --ipa` makes an upload-ready `xtool/Stride-AppStore.ipa` on the PC. xtool's Release `.ipa` (`xtool/Stride.ipa`) lacks four things Xcode adds, so `tools/xtool/appstore_ipa.py` adds them:

1. **The compiled icon catalog.** `actool` only runs on macOS, so `ios.yml`'s `appstore_assets` job builds the app with Xcode and publishes `Assets.car`, the loose `AppIcon*.png` files and the Info.plist keys to the `appstore-assets` branch. They're kept in `Resources/AppStore/`. The script copies them in, sets `CFBundleIcons` and `CFBundleIconName`, and warns when `Resources/Assets.xcassets` has changed since. After changing the icon, run `gh workflow run ios.yml --ref <branch> -f appstore_assets=true`, then `git fetch origin appstore-assets && git archive origin/appstore-assets AppStore | tar -x -C Resources` and commit.
2. **Xcode's Info.plist keys** (`DTXcode`, `DTSDKBuild` and the rest), in the app and every extension. They're read from the SDK xtool compiled with, in `~/.config/xtool/darwin.xtoolsdk`. `BuildMachineOSBuild` and `DTCompiler` have no Linux equivalent, so they come from the Mac build. On 2026-12-12 both sources said Xcode 27.1 (27A9275) and iOS SDK 27.1 (24A94232).
3. **App Store profiles.** The script looks through `*.mobileprovision` in the repo folder (or `STRIDE_PROFILES_DIR`). It uses only App Store profiles that haven't expired, matched to each bundle ID, and embeds each as `embedded.mobileprovision`. An extension without its own profile is left out of the `.ipa`, with a note. To ship the widget and share extension, make App Store profiles for `dev.projectgo.stride.widgets` and `dev.projectgo.stride.share` and put them next to the app's.
4. **A distribution signature.** Each bundle is signed with entitlements from `Stride.release.entitlements` (the extensions use their own files), cut down to what its profile grants, plus the profile's identifiers and `beta-reports-active`. The script names anything it leaves out, such as NFC, WeatherKit or an App Group missing from the App ID. Signing uses [rcodesign](https://github.com/indygreg/apple-platform-rs) with the Apple Distribution certificate (the first `*.cer` in the repo folder or the profiles folder, or `STRIDE_DIST_CERT`) and its key (`~/stride-dist.key`, or `STRIDE_DIST_KEY`). The script checks that the certificate is in the profile. Extensions are signed first, then the app. An empty `PlugIns` folder is removed when every extension is left out.

To install rcodesign once: download `apple-codesign-0.29.0-x86_64-unknown-linux-musl.tar.gz` from the [apple-codesign 0.29.0 release](https://github.com/indygreg/apple-platform-rs/releases/tag/apple-codesign%2F0.29.0), check that `sha256sum` prints `dbe85cedd8ee4217b64e9a0e4c2aef92ab8bcaaa41f20bde99781ff02e600002` (the release's `SHA256SUMS` lists the same), then copy the `rcodesign` binary from the tarball to `~/.local/bin/`. The script looks there, on `PATH`, or in `RCODESIGN`.

The build number is the UTC time as `yymmddHHMM` unless `STRIDE_BUILD_NUMBER` is set, so every run can be uploaded. Two builds made in the same minute share a number, and App Store Connect takes only one of them. Those numbers are higher than the GitHub run numbers the Xcode route uses, so pick one route per version.

At the end the script runs `xtool upload --check`, which needs no login. To send it: `xtool upload xtool/Stride-AppStore.ipa --wait` (needs `xtool auth login --mode key`). `python3 tools/xtool/test_appstore_ipa.py` runs the script's tests. CI runs them too, along with an unsigned run on xtool's real `.ipa`.

Signing files stay out of Git: `.gitignore` covers `*.cer`, `*.mobileprovision`, `*.p12`, `*.key` and `*.pem`.

## Icon and branding

- `Resources/Stride/AppIcon.png` (1024 x 1024, opaque) is the white logo from the transparent SVG, flattened onto black. App Store icons can't have transparency, and iOS shows a transparent icon on black anyway. All other sizes are in `Resources/Stride/AppIcon/`, and `Resources/Assets.xcassets/AppIcon.appiconset` has the same icon for the Xcode build. Regenerate them with `tools/icon/make-stride-icons.py`.
- In-app branding (onboarding, Tools, the Plus screen) uses the non-transparent version, white on black, drawn from the SVG paths in `Sources/Stride/Features/Branding/StrideLogo.swift`.
- Splash screen: `LaunchLogo.png` (white on black) centred by `UILaunchScreen`.
- Original vectors: `Resources/Stride/Branding/StrideLogo-transparent.svg` and `StrideLogo-black.svg`.

## Layout

```
.
├── Package.swift              products: Stride (app), StrideWidgets, StrideShare
├── xtool.yml                  bundle IDs, Info.plists, entitlements, icon, resources
├── Info.plist                 app Info.plist keys (merged with xtool's defaults)
├── Stride.entitlements        development entitlements (Xcode build, run.sh phone builds)
├── Stride.release.entitlements App Store entitlements (Xcode archive, run.sh --ipa)
├── Extensions/                Info.plist and entitlements for the two extensions
├── run.sh                     attach the iPhone, build, sign and install; --ipa for release
├── tools/xtool/               dev_sign.py (phone builds), appstore_ipa.py (--ipa), their tests
├── Sources/
│   ├── Stride/                the app (@main in StrideApp.swift)
│   │   ├── Configuration/     AppConfiguration.swift, Capabilities.swift
│   │   ├── Data/              HealthKit, stores, coach, reminders, widget bridge
│   │   ├── DesignSystem/      theme, type, motion, Liquid Glass
│   │   ├── Features/          one folder per feature (see table above)
│   │   └── Intents/           Siri and Shortcuts
│   ├── StrideShared/          App Group store, widget state, Live Activity attributes, Open Stride intent
│   ├── StrideWidgets/         widget + Live Activity extension
│   └── StrideShare/           share extension
├── Packages/ProjectGoKit/     scores, goals, streaks and plans (Foundation only, own tests)
├── Resources/Stride/          icon sizes, launch logo, privacy manifest, logo SVGs
├── Tests/StrideTests/         protocol tests with fakes
├── Tests/AppTests/            app tests (Xcode)
├── Watch/, WatchWidgets/, Widgets/   Watch app and Xcode widgets (GitHub Actions)
├── project.yml                XcodeGen spec for the Mac build
└── docs/                      Obsidian vault
```

## Notes

- **Core ML model.** The classifier uses Vision's built-in image classifier, which is a Core ML model that ships with iOS. A custom `.mlmodel` has to be compiled to `.mlmodelc` with Xcode's `coremlc`, which doesn't run on Linux. Compile one on a Mac (`xcrun coremlcompiler compile Model.mlmodel .`), name it `StrideClassifier.mlmodelc`, add it to `resources:` in `xtool.yml`, and `VisionImageClassifier` uses it instead.
- **Siri phrases.** App Intents need a metadata step that only Xcode runs, so Siri phrases may not appear in xtool builds; the widget's tap-to-open uses `widgetURL` too, so it works either way.
- **Simulator.** NFC, Bluetooth, the camera, AR and push need a real iPhone.
- **Free Apple IDs and xtool's own signing** are no longer used for phone builds (2026-12-13). xtool's `XTL-` profiles never granted NFC or WeatherKit, which is why phone builds used to leave those out. The App Group ID is still worked out from the bundle ID at runtime, so an `XTL-` build would keep working if anyone goes back to it.

## Building on a Mac

```bash
brew install xcodegen && xcodegen generate && open Stride.xcodeproj
cd Packages/ProjectGoKit && swift test        # domain tests, no simulator
```

## Docs

Open the repo folder in Obsidian and start at `docs/Vault Home.md`. Current state: [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md).
