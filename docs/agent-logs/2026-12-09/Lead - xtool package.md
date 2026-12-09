---
type: handoff
date: 2026-12-09
tags: [handoff, xtool, build]
---

# xtool package: install from Windows without a Mac

**Why:** the owner wants the app on their own iPhone (iOS 27.2) and has no Mac. They use WSL2 Ubuntu on Windows 11 with [xtool](https://github.com/xtool-org/xtool) and usbipd-win, and asked for a plain Swift package plus a script, so that installing comes down to plugging in the phone and running `~/run.sh`. Decision in [[ADR-0006 A Swift package for xtool]].

**What was done** (branch `feature/xtool`, [PR 2](https://github.com/bodhidwyer/project-go-ios/pull/2)):

- `aad4f10`: the repo root became the Swift package. `Package.swift` has one library product, `ProjectGo`, which depends on `Packages/ProjectGoKit`. `xtool.yml`, `Info.plist` and `ProjectGo.entitlements` (HealthKit only) sit beside it. `App/` moved to `Sources/ProjectGo/`, with `Shared/` and `WatchShared/` inside. `project.yml` points at the new paths, and XcodeGen writes its own plist and entitlements into `Xcode/` so they can't collide with the package's.
- Same commit: SwiftData is out, because the open-source toolchain xtool uses on Linux can't expand its macros. `RecordFile` keeps the water log and walking plans as JSON in Application Support, written atomically with file protection. A file that won't decode is renamed aside so the next save doesn't destroy it. No user data existed to migrate.
- Same commit: `run.sh` and `tools/xtool/check-package.sh`. The script was tested here against stubbed `usbipd.exe`, `xtool`, `swift` and sysfs, and passes shellcheck. The check script was tested by planting a `#Preview` and seeing it fail.
- `59d80b7`: a `package` job in `ios.yml`. It runs both scripts through their checks, builds the package for `arm64-apple-ios26.0` with SwiftPM, then installs xtool with Homebrew and runs `xtool dev build`. It lives in `ios.yml` because GitHub only dispatches workflows that already exist on `main`.
- `087dbdd`: README with the Windows steps, CLAUDE.md, agent notes and vault paths.

**Verified:** `378fa6e`, test run [48304063548](https://github.com/bodhidwyer/project-go-ios/actions/runs/48304063548) on `xcode-27` (macOS 27, Xcode 27.1, Swift 6.4). 90 of 90 kit tests and 42 of 42 app tests passed on the iPhone Duo simulator (iOS 27.2); `HydrationStoreTests`, `PlanStoreTests` and `RecordFileTests` all passed. The Watch app built, and there were no compiler warnings. The `package` job built the package with SwiftPM for `arm64-apple-ios26.0` with no warnings, then xtool 1.24.0 ran `xtool dev build` and wrote `xtool/ProjectGo.app` (13.6 MB arm64 binary, entitlements applied, both Health usage strings in its Info.plist). That is xtool on macOS with Xcode's toolchain. The Linux build on the owner's PC and a run on a real phone are still to come.

The first four dispatches, 09:27 to 10:20 UTC, never got a Mac: GitHub ended three with "The job was not acquired by Runner of type hosted even after multiple attempts", and the first was cancelled after 15 minutes in the queue. The same label picked up jobs at once at 12:40.

**Open:**
- The owner runs `~/run.sh` on their PC. The first run needs their Ubuntu password, an Xcode 27.x `.xip` in Windows Downloads, their Apple ID in `xtool auth login`, Developer Mode, and trusting the profile on the phone.
- The PC's own Claude made a `~/ProjectGo` and `~/run.sh` before this branch existed. Swap them for a clone of `feature/xtool` (see README) so the PC runs the code CI builds.
- Merge PR 2 into `main` once the owner agrees.
