---
type: status
updated: 2026-12-07
tags: [status]
---

# Project status

**Milestone:** 0 (reconnaissance) done; 1 (design foundation) and 2 (main experience) under way.

## Works, verified

GitHub Actions run [47939388317](https://github.com/bodhidwyer/project-go-ios/actions/runs/47939388317) on commit `1d8a24a`, 2026-12-07: macOS 15 runner, Xcode 16.4, Swift 6.1.2 (Swift 6 language mode, complete concurrency checking), iOS 18.5 simulator SDK, iPhone SE (3rd generation) simulator.

- `swift test` in ProjectGoKit: 55 of 55 passed.
- App target builds with no errors.
- App tests: 8 of 8 passed (hydration store persistence, Health mirroring without duplicates, retry after a failed write, import idempotence, undo, formatting, reminder hours).

Not yet verified: how any screen looks. No screenshots have been taken; that needs a simulator we can see (Revyl).

## Written and building, not yet visually checked

- ProjectGoKit domain package with 55 unit tests across calendar, goals, water ledger, streaks, summaries, planner, walk windows and achievements.
- App shell: themes (Night, Paper, Signal, Focus), tokens, components (track bar, animated bottle, metrics, buttons).
- HealthKit service (steps, distance, energy, floors, water read/write with sync identifiers), activity and hydration stores, SwiftData persistence, reminders.
- Screens: onboarding, Today, Water (log, edit, delete, undo, custom sizes), You/Settings.
- App tests for the hydration store using a fake Health provider.
- CI: `.github/workflows/ios.yml`, manual trigger, macOS 15 runner.

## Next

1. Steps history screen, Insights, Streaks detail, Plan screen (logic already exists).
2. Revyl remote Mac for screenshots and visual QA (needs the owner to approve Revyl's $5 card credit).
3. Widgets, Watch app, App Intents.

## Blockers

- None for the repo. It exists and main is pushed.
- No visual QA until a simulator is available.

## Decisions

- Mac route: GitHub Actions now, Revyl later (owner's choice, 2026-12-07).
- [[ADR-0001 XcodeGen and a domain package]]
- [[ADR-0002 Rule-based walking planner]]
