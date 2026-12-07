# PROJECT GO: notes for coding agents

Native SwiftUI iPhone app (Watch and widgets planned) for steps and water. Every feature free. Working name "PROJECT GO", set only in `App/Configuration/AppConfiguration.swift` and `project.yml`.

## Where things are

- `Packages/ProjectGoKit`: domain rules (Foundation only). Put logic here first, with tests.
- `App/DesignSystem`: theme, tokens, type, motion, haptics. Use semantic colours (`theme.activity`, `theme.sheet`...), never hex in views.
- `App/Data`: HealthKit actor behind `HealthDataProviding`, stores, SwiftData, reminders. Views never touch HealthKit or SwiftData directly.
- `App/Features`: screens.
- `docs/`: Obsidian vault and project memory. Start at `docs/Vault Home.md`; current state in `docs/PROJECT_STATUS.md`.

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
