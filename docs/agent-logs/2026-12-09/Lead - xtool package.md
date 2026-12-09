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

**Verified:** nothing compiled yet. Every dispatch of `ios.yml` on this branch sat in the queue for the `xcode-27` runner and GitHub gave up with "The job was not acquired by Runner of type hosted even after multiple attempts". The same label started jobs within a minute earlier the same day, so this looks like runner capacity rather than the workflow. Run IDs are in [[PROJECT_STATUS]].

**Open:**
- Get one green `ios.yml` run on this branch: 90 kit tests, the app tests (now with `RecordFileTests` and the rewritten store tests), the Watch build and the `package` job. Fix whatever it finds.
- The owner runs `~/run.sh` on their PC. The first run needs their Ubuntu password, an Xcode 27.x `.xip` in Windows Downloads, their Apple ID in `xtool auth login`, Developer Mode, and trusting the profile on the phone.
- The PC's own Claude made a `~/ProjectGo` and `~/run.sh` before this branch existed. Swap them for a clone of `feature/xtool` (see README) so the PC runs the code CI builds.
- Merge PR 2 once it's green and the owner agrees.
