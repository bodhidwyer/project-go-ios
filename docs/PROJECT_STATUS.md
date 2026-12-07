---
type: status
updated: 2026-12-07
tags: [status]
---

# Project status

**Milestone:** 0 (reconnaissance) done; 1 (design foundation) and 2 (main experience) under way.

## Works, verified

Nothing has been compiled yet. The cloud workspace that wrote this code has no Swift toolchain, and Swift downloads are blocked there. The first real check is the GitHub Actions run.

## Written, waiting for the first build

- ProjectGoKit domain package with 55 unit tests across calendar, goals, water ledger, streaks, summaries, planner, walk windows and achievements.
- App shell: themes (Night, Paper, Signal, Focus), tokens, components (track bar, animated bottle, metrics, buttons).
- HealthKit service (steps, distance, energy, floors, water read/write with sync identifiers), activity and hydration stores, SwiftData persistence, reminders.
- Screens: onboarding, Today, Water (log, edit, delete, undo, custom sizes), You/Settings.
- App tests for the hydration store using a fake Health provider.
- CI: `.github/workflows/ios.yml`, manual trigger, macOS 15 runner.

## Next

1. Repo created and pushed, then the first CI run. Fix whatever the compiler finds.
2. Steps history screen, Insights, Streaks detail, Plan screen (logic already exists).
3. Revyl remote Mac for screenshots and visual QA (needs the owner to approve Revyl's $5 card credit).
4. Widgets, Watch app, App Intents.

## Blockers

- GitHub repo must be created by the owner (session can't create repos).
- No visual QA until a simulator is available.

## Decisions

- Mac route: GitHub Actions now, Revyl later (owner's choice, 2026-12-07).
- [[ADR-0001 XcodeGen and a domain package]]
- [[ADR-0002 Rule-based walking planner]]
