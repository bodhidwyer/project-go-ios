# PROJECT GO

A native iPhone app for two daily habits: walking and drinking water. Steps come from Apple Health, water is logged in a tap, and every feature is free. No accounts, ads or subscriptions.

"PROJECT GO" is a working name. It's defined in `App/Configuration/AppConfiguration.swift` and `project.yml` so it can be changed in one place.

## Status

Early. The domain logic, app shell and first screens (onboarding, Today, Water, Settings) are written but have **not been compiled yet**. See [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md) for what's verified and what isn't, and [`docs/product/feature-matrix.md`](docs/product/feature-matrix.md) for every feature's state.

## Stack

SwiftUI, SwiftData, HealthKit, Swift Charts, UserNotifications. Swift 6, iOS 17+. No third-party dependencies. Widgets, Apple Watch and App Intents come next.

## Building (on a Mac)

```bash
brew install xcodegen
xcodegen generate
open ProjectGo.xcodeproj

# Domain tests only, no simulator needed
cd Packages/ProjectGoKit && swift test
```

From Windows, run the **iOS build and test** workflow on GitHub Actions (`gh workflow run ios.yml`). See `docs/engineering/Remote Mac Setup.md`.

## Layout

| Path | What's there |
|---|---|
| `Packages/ProjectGoKit` | Pure domain logic and its tests |
| `App/` | The iPhone app (design system, data layer, features) |
| `Tests/AppTests` | App integration tests |
| `docs/` | Obsidian vault: research, design, architecture, status |
| `project.yml` | XcodeGen spec |

## Docs

Open `docs/` as an Obsidian vault and start at **Vault Home**.
