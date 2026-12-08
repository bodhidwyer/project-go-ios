---
type: handoff
date: 2026-12-08
agent: Lead
tags: [handoff]
---

# Platform features and first visual QA

## Done

- Plan, Insights, Streak, Achievements screens; walking plans saved in SwiftData (`PlanStore`).
- Widgets (steps, water with a log button, Lock Screen), App Intents and App Shortcuts, Watch app and complications, share cards with day/week/year recaps, walk suggestions with on-device sun times plus WeatherKit forecast.
- Streak nudge now scheduled per day so it can skip days the goal is met.
- Screenshot workflow (`.github/workflows/screenshots.yml`) with Debug-only fixture mode (`App/Debug/LaunchFixtures.swift`). Launch args: `-PGFixtures`, `-PGTheme`, `-PGTab`, `-PGScreen`.
- Visual QA rounds 1 and 2; fixes listed in [[PROJECT_STATUS]].

## Evidence

- Tests: run 47954596972, `f78656b`: 65 kit, 19 app, all passing.
- Screenshots: run 47954593337, `f78656b`, iPhone 16 Pro, iOS 26.2. See [[QA 2026-12-08]].

## Lessons

- Swift 6 runtime isolation checks only fire when code actually runs. Completion handlers written inside `@MainActor` types crash when called off the main queue. Keep framework callbacks in `nonisolated` helpers.
- Unit tests didn't catch the crash because onboarding gates the code path. The screenshot run did. Run it after any change to app startup.

## Next

See [[PROJECT_STATUS]] "Next".
