---
type: architecture
status: active
updated: 2026-12-07
tags: [architecture]
---

# Architecture

## Shape of the repo

```
project.yml              XcodeGen spec (the .xcodeproj is generated, never committed)
Packages/ProjectGoKit/   Pure domain logic: Foundation only, fully unit tested
App/
  Configuration/         Brand name, app group, deep links (one place to rename)
  DesignSystem/          Theme, tokens, type, motion, haptics
  Components/            TrackBar, Bottle, Metric, buttons, formatting
  Data/HealthKit/        HealthDataProviding protocol, HealthKitService actor, ActivityStore
  Data/Persistence/      Preferences (App Group defaults), WaterRecord and walking plans as JSON files (RecordFile), HydrationStore
  Data/Notifications/    ReminderScheduler
  Features/              Onboarding, Today, Water, Settings, Root
Tests/AppTests/          Store + formatting tests with a fake Health provider
docs/                    This Obsidian vault
```

See [[ADR-0001 XcodeGen and a domain package]] for why it's split this way.

## Layers

1. **ProjectGoKit (domain).** `DayKey`, `Period`, `GoalProgress`, `GoalHistory`, `HydrationLedger`, `StreakCalculator`, `PeriodSummary`, `PersonalRecords`, `WalkingPlanner`, `PlanAdherence`, `WalkWindowRecommender`, `AchievementEvaluator`. No UI or platform imports. The widgets and Watch app will link the same package, so a streak means the same thing everywhere.
2. **Data.** Stores are `@MainActor @Observable` classes that call the domain and talk to platforms through protocols. `HealthKitService` is an actor and the only type that touches HealthKit queries.
3. **Features.** SwiftUI views read stores from the environment and the theme from `\.theme`. Views never call HealthKit or touch the saved files directly.

## Key data rules

- **Days, not dates.** Everything daily is keyed by `DayKey`, resolved with the calendar in effect at the time. DST days are 23 or 25 hours and the tests cover both.
- **Missing is not zero.** Health statistics only return days with samples. Missing days stay out of averages and lows, and the UI shows a dash, never a fake 0. Today is the exception: once access has been requested, no samples today means zero steps.
- **Goals have history.** A day is judged against the goal that was active that day.
- **Water's source of truth is local.** The JSON water log first, then mirror to Health in the background. Each mirror uses `HKMetadataKeySyncIdentifier` (our entry UUID) with a rising sync version, so edits replace instead of duplicate. Our own samples are excluded on import, and imports are de-duplicated by Health UUID.
- **Steps are never written.** The app only reads activity.

## Concurrency

Swift 6 language mode with complete checking. Domain types are value types and `Sendable`. UI-facing stores are main-actor isolated. HealthKit work runs on the `HealthKitService` actor; `ActivityStore.refresh()` runs its five queries concurrently with `async let`.

## Data sharing for widgets and Watch (planned)

Preferences already live in App Group defaults. Widgets will read a small snapshot (today's steps, water, goals, streak) written by the app on every refresh, plus their own Health queries where WidgetKit allows. Watch gets the same snapshot over WatchConnectivity and logs water back through it. Details go in a Widget and Watch architecture note once built.
