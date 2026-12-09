---
type: decision
status: accepted
date: 2026-12-09
tags: [decision, build, persistence]
---

# ADR-0006: A Swift package for xtool

## Context

The owner has no Mac and wants the app on their own iPhone (iOS 27.2). They build on Windows 11 with WSL and [xtool](https://github.com/xtool-org/xtool), which turns a SwiftPM package into a signed app and installs it over USB with a free Apple ID. xtool compiles with the open-source Swift toolchain on Linux. That toolchain has the Observation macros but not the macro plugins that ship only inside Xcode, and xtool can't compile asset catalogs. SwiftData's `@Model` is one of those macros, and the app used it for the water log and walking plans.

## Decision

- The repo root is the package: `Package.swift` with one library product (`ProjectGo`), `xtool.yml`, a partial `Info.plist`, `ProjectGo.entitlements` (HealthKit only) and `run.sh`. App code moved from `App/`, `Shared/` and `WatchShared/` to `Sources/ProjectGo/`. `ProjectGoKit` stays its own package and the root depends on it by path, so `swift test` still runs its tests on any machine.
- `project.yml` keeps building the same sources with Xcode on GitHub, along with the Watch app, widgets and app tests. XcodeGen now writes its Info.plist and entitlements to `Xcode/`.
- SwiftData is gone. `RecordFile<Record>` saves a Codable list as one JSON file in Application Support, written atomically. A file that doesn't decode is renamed and kept, and the list starts empty. A file that can't be read at all is left alone and the store works in memory for that session. `WaterRecord` and `WalkingPlanRecord` are structs now. Screens hold copies, so `PlanStore` applies every change by id.
- `tools/xtool/check-package.sh` fails CI on Apple-only macros, SwiftData imports, or asset and string catalogs inside the package. The `package` job in `ios.yml` builds the package for iPhone with SwiftPM, then with xtool itself.
- The floor stays iOS 26 because of Liquid Glass. The owner's request said iOS 16+, and their phone runs 27.2.

## Consequences

- The xtool build is the iPhone app only. The Watch app and widgets need Xcode. WeatherKit needs the paid program, so live weather is off there. Siri and Shortcuts actions need Xcode's App Intents metadata step, so they don't show up in the xtool build.
- Whole-file rewrites are fine at this size, a few hundred drinks a year. If the log ever grows large, split it by year.
- No migration was needed, because the app had never been installed anywhere but simulators.
