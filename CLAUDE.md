# PROJECT GO: notes for coding agents

Native SwiftUI iPhone app "Stride" for steps, water, sleep and recovery, plus system features (Tools tab, AR tab, widget, Live Activity, share extension). Every feature free. App name "Stride", set in `Sources/Stride/Configuration/AppConfiguration.swift` and `project.yml`.

## Where things are

- `Packages/ProjectGoKit`: domain rules (Foundation only). Put logic here first, with tests.
- `Sources/Stride/DesignSystem`: theme, tokens, type, motion, haptics. Use semantic colours (`theme.activity`, `theme.sheet`...), never hex in views.
- `Sources/Stride/Data`: HealthKit actor behind `HealthDataProviding`, stores, reminders. The water log and walking plans are JSON files (`RecordFile`), not SwiftData. Views never touch HealthKit or the files directly.
- `Sources/Stride/Features`: screens.
- `docs/`: Obsidian vault and project memory. Start at `docs/Vault Home.md`; current state in `docs/PROJECT_STATUS.md`.

## Two builds of one app

- The repo root is a Swift package (`Package.swift`, `xtool.yml`, `Info.plist`, `Stride.entitlements`). The owner builds and installs the iPhone app with xtool from WSL: `~/run.sh` (see README). xtool compiles with the open-source Swift toolchain on Linux, so no SwiftData, no `#Preview`/`@Entry`/other Apple-only macros, no asset or string catalogs in `Sources/`. `tools/xtool/check-package.sh` enforces this in CI.
- `project.yml` (XcodeGen) builds the same sources plus the Watch app, widgets and app tests on GitHub's Macs. Keep its usage strings in step with `Info.plist`.

## Building

No Xcode on the owner's Windows PC. Build with GitHub Actions (`gh workflow run ios.yml --ref <branch>`, manual trigger, costs macOS minutes) or a Revyl remote Mac (needs the owner's go-ahead; see `docs/engineering/Remote Mac Setup.md`). On a Mac: `xcodegen generate`, then build the `ProjectGo` scheme. `swift test` in `Packages/ProjectGoKit` runs domain tests.

## Rules

- No fake data in the app. Fixtures only in tests and previews, labelled as such. Missing data shows a dash, not zero.
- Never write step samples to Health. Water writes use `HKMetadataKeySyncIdentifier`.
- Don't claim a build, test run, screenshot or simulator session happened unless it did. Record results with commit SHA and simulator model.
- No paid services, API keys or third-party packages without the owner's approval. Never commit secrets, signing files or health data.
- Respect Dynamic Type and Reduce Motion. No emoji in UI. SF Symbols only.
- Branches for features; `main` stays green. Don't force-push shared branches.
- After meaningful work: update `docs/PROJECT_STATUS.md`, the feature matrix, and add a handoff in `docs/agent-logs/`.

## Agents

Project agents live in `.claude/agents/`. See `docs/engineering/Agent Operating Model.md` for who owns which files.
