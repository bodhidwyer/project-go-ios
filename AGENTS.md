# Stride: notes for Codex

This file is for OpenAI Codex. Claude reads `CLAUDE.md`, which holds the same rules. If you change a rule, change it in both files.

Native SwiftUI iPhone app "Stride" for steps, water, sleep and recovery, plus system features (Tools tab with AR, widgets, Live Activity, share extension, Apple Watch app). The core app is free. Stride Plus (monthly, yearly or lifetime) unlocks 25 extras listed in `docs/product/feature-expansion.md`. The app name is set in `Sources/Stride/Configuration/AppConfiguration.swift` and `project.yml`.

## Where things are

- `Packages/ProjectGoKit`: domain rules, Foundation only. Put logic here first, with tests.
- `Sources/Stride/DesignSystem`: theme, tokens, type, motion, haptics. Views use semantic colours (`theme.activity`, `theme.sheet`), never hex.
- `Sources/Stride/Data`: the HealthKit actor behind `HealthDataProviding`, stores and reminders. The water log and walking plans are JSON files (`RecordFile`), not SwiftData. Views never touch HealthKit or the files directly.
- `Sources/Stride/Features`: screens. Plus features check `services.plus.isUnlocked` and show `PlusLockedCard(feature:)` when locked; `PlusFeature` lists them. Never move a free feature, or access to someone's own history, behind Plus.
- In-app AI text comes from Apple's on-device model through `Data/Coach/OnDeviceAI.swift`, with a plain fallback everywhere. The app has no cloud AI and no API keys. Using Codex on this repo doesn't change that: don't add an OpenAI (or any other) client to the app.
- `docs/`: Obsidian vault and project memory. Start at `docs/Vault Home.md`. Current state is in `docs/PROJECT_STATUS.md`.

## Two builds of one app

- The repo root is a Swift package (`Package.swift`, `xtool.yml`, `Info.plist`, `Stride.entitlements`). The owner builds and installs with xtool from WSL using `~/run.sh` (see README). xtool uses the open-source Swift toolchain on Linux, so: no SwiftData, no `#Preview`, `@Entry` or other Apple-only macros, and no asset or string catalogs in `Sources/`. `tools/xtool/check-package.sh` enforces this in CI. Run it before you push.
- `project.yml` (XcodeGen) builds the same sources plus the Watch app, widgets and app tests on GitHub's Macs. Keep its usage strings in step with `Info.plist`. Watch and widget code only gets compiled there, so a Linux build passing proves nothing about them.

## Building and testing

- There's no Xcode on the owner's Windows PC. The full build is GitHub Actions: `gh workflow run ios.yml --ref <branch>` (manual, costs macOS minutes, so ask first).
- `swift test` in `Packages/ProjectGoKit` runs the domain tests anywhere Swift 6.2 runs, including Linux and Docker (`swift:6.2-noble`).
- Don't say a build, test run, screenshot or simulator session happened unless it did. Record results with the commit SHA and simulator model.

## Rules

- No fake data in the app. Fixtures only in tests and previews, labelled as fixtures. Missing data shows a dash, not zero.
- Never write step samples to Health. Water writes use `HKMetadataKeySyncIdentifier`.
- No paid services, API keys or third-party packages without the owner's approval. Stride Plus is sold only through StoreKit. Never commit secrets, signing files or health data.
- Respect Dynamic Type and Reduce Motion. No emoji in UI. SF Symbols only.
- Font is Geist. Don't switch it.

## Git

- Work on a feature branch, never straight on `main`. `main` stays green. Don't force-push shared branches.
- Commit as you go and push before you stop. Uncommitted edits left in the owner's checkout have been lost track of before.
- Open a draft PR into `main` and say in it what you ran and what you didn't.
- After meaningful work: update `docs/PROJECT_STATUS.md`, the feature matrix, and add a handoff in `docs/agent-logs/<date>/`.

## Reviews

When asked to review a PR, focus on: HealthKit correctness and date boundaries, anything that would break the xtool Linux build, privacy (health data must stay on the device), Plus gating rules above, and accessibility. Skip style nits.
