---
type: handoff
date: 2026-12-09
tags: [handoff, stride, release, build]
---

# Stride: Mac build, icons and TestFlight

**Why:** the owner asked for a full, App Store-ready app (paid team now) and named it Stride. The app code was written on the owner's PC, where xtool can build it directly; see [[Windows - Pulse upgrade]]. This side did the parts that need a Mac or touch release: the Xcode project, CI, the TestFlight workflow, icons and the docs.

**What was done** (branch `feature/stride`, [PR 4](https://github.com/bodhidwyer/project-go-ios/pull/4)):

- `efcad54` (from `feature/testflight`, PR 3): `ios.yml` gets a `testflight` input. The job checks the four secrets, writes the API key to the runner's temp folder with owner-only permissions, stamps the build number from the run number, archives with automatic signing and uploads with `xcodebuild -exportArchive`. It deletes the key at the end whatever happens. The `package` job also runs `xtool dev build --configuration release --ipa` and checks the `Payload`. Setup steps in [[App Store release]].
- `3393728`: `project.yml` renamed to Stride. New targets `StrideShared` (framework), `StrideWidgets` and `StrideShare`, built from the same folders xtool uses. The older Health widgets moved to `dev.projectgo.stride.healthwidgets` so two extensions don't claim `.widgets`. `screenshots.yml`, `motion.yml` and `sim-build.yml` read the new project, scheme and bundle IDs.
- `a125717`:
  - `tools/icon/make-stride-icons.py` renders every icon from the owner's SVG with cairosvg. The PC's first icons had the mark at about a third of the height, and the dark and tinted files were identical to the light one. Now the mark fills 58%, dark and tinted are transparent so iOS can colour them, and the launch logo is a rounded black tile that reads on both system backgrounds. The launch logo is also written to `LaunchLogo.imageset` for Xcode, and the Xcode app now takes only the asset catalog and the privacy manifest from `Resources/`.
  - `Stride.release.entitlements` was not a valid plist: its header comment contained `--`, which XML forbids inside comments. Reworded and checked with `plistlib`, along with every other plist and entitlements file.
  - App Groups are free on xtool (its `AppGroupEntitlement` capability is `isFree: true`), so they're no longer flagged as paid-only in the entitlements, `Capabilities.swift` and the README.
  - The team ID is out of every file. It lives in the `APPLE_TEAM_ID` secret and in `xtool auth login`.
  - `StrideSharedIntents: AppIntentsPackage` in the shared framework, included by the app and the widget extension, so Xcode's metadata step can find `OpenStrideIntent`, which the widget's button runs.

**Verified:** all plist, entitlements, JSON and YAML files parse; `tools/xtool/check-package.sh` passes; icon sizes measured (mark 596 of 1024 px tall).

**Not verified:**

- Nothing on this branch has compiled on a Mac yet. Runs 48320495295 and 48325920903 on `a125717` were both cancelled after 15 minutes in the queue: "The job was not acquired by Runner of type hosted even after multiple attempts". The same happened between 09:27 and 10:35 UTC, then cleared.
- The TestFlight job has never run. It needs the owner's App ID, app record, agreements and API key first.
- Whether `UILaunchScreen` finds the loose `LaunchLogo.png` in the xtool build, where there's no asset catalog. Check on the phone.
- `StepsTodayIntent` returns 0 to Shortcuts when steps are unknown (it says so in the dialog). Worth an optional return value later.

**Next:** get PR 4 green, fix whatever Xcode finds, install on the owner's phone with `~/run.sh`, then a first TestFlight upload.
