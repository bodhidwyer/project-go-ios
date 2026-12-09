---
type: handoff
date: 2026-12-09
branch: feature/pulse
---

# Pulse upgrade (Windows box, xtool in WSL)

Owner asked for the app to become **Pulse**, App Store-ready, with a long list of system features. Done on `feature/pulse`, branched from `feature/xtool`.

## What changed

- Module renamed `Sources/ProjectGo` to `Sources/Pulse`; display name, URL scheme (`pulse://`), App Group (`group.dev.projectgo.pulse`) and bundle IDs (`dev.projectgo.pulse`, `.widgets`, `.share`) changed. Xcode scheme and target names stay `ProjectGo` so the workflows keep working.
- New icon from the owner's logo (`Resources/Pulse`, `tools/icon/make-pulse-icons.py`). In-app logo drawn from the SVG paths (`Features/Branding/PulseLogo.swift`).
- Feature modules behind protocols, wired through `Features/Tools/FeatureServices.swift`: notifications (APNs), StoreKit 2, haptics, location + map, camera, photos, Face ID + Keychain, Bluetooth, NFC, Vision classifier, AR, Live Activity. New Tools and AR tabs. Onboarding has the logo and a notifications/location page. You > Private is Face ID-locked.
- New SwiftPM targets: `PulseShared`, `PulseWidgets` (widget + Live Activity), `PulseShare` (share extension), declared under `extensions:` in `xtool.yml`.
- `Info.plist` has every usage string; `Pulse.entitlements` / `Pulse.release.entitlements`; `Resources/Pulse/PrivacyInfo.xcprivacy`; `Configuration/Capabilities.swift`.
- `run.sh --ipa` builds a release `.ipa`.

## Verified

- `xtool dev build` (debug) succeeds in WSL with Swift 6.4.3 and the iOS 27.1 SDK: Pulse.app with PulseWidgets.appex and PulseShare.appex, merged Info.plist checked.
- `xtool dev build --configuration release --ipa` without extensions succeeds (`Pulse.ipa`, 3.5 MB).

## Not verified

- Nothing installed or run on a device. Not signed.
- Release build with extensions fails: xtool 2.0.0-beta.2's strip step crashes llvm-objcopy on the appex binaries. run.sh falls back to an app-only ipa.
- Xcode build from `project.yml` (new `PulseShared` framework target, repo-root Info.plist/entitlements) not run on a Mac yet.
- `Tests/PulseTests` not run (needs a Mac).
- App Store upload still needs distribution signing and an asset-catalog icon (Assets.car), both Mac steps.

## Renamed to Stride (same day)

The owner renamed the app to **Stride** right after asking for Pulse. Everything above now reads Stride: modules `Stride`, `StrideShared`, `StrideWidgets`, `StrideShare`; bundle IDs `dev.projectgo.stride`, `.widgets`, `.share`; App Group `group.dev.projectgo.stride`; URL scheme `stride://`; product `dev.projectgo.stride.supporter`; `Stride.entitlements`; `Resources/Stride`. Branch `feature/stride`. Debug xtool build passes after the rename.

## run.sh fixes (2026-12-10)

- `run.sh --ipa` now builds `Stride.ipa` with both extensions. llvm-objcopy segfaults stripping the appex binaries, so `expose_llvm_tools` installs wrappers in `~/.local/share/stride-tools` that keep a binary unstripped when stripping fails. Verified in WSL: release `Stride.ipa`, 3.8 MB, `PlugIns/StrideWidgets.appex` and `PlugIns/StrideShare.appex` present. Unsigned.
- `check_sdk` reinstalled the SDK on every run: under `set -o pipefail`, `xtool sdk status | grep -q` failed when grep closed the pipe. It now reads the output first. Verified: the second `run.sh --ipa` skipped the install.
- Signed with `xtool dev build --sign` (password login, the owner's paid team). First attempt failed: "An Application Group with Identifier 'group.XTL-<team ID>.dev.projectgo.stride' is not available" (the three targets registered it at once); the retry signed all three bundles. Profiles are xtool's 7-day ones and grant only HealthKit (plus health-records, background delivery) and App Groups; xtool dropped aps-environment, NFC and WeatherKit from the signature. Because the group is prefixed, `AppConfiguration.appGroup` and `StrideShared.appGroup` now derive it from the bundle ID. Not installed: the iPhone wasn't plugged in.
