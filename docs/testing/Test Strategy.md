---
type: testing
updated: 2026-12-07
---

# Test strategy

| Layer | Where | Runs on | What it proves |
|---|---|---|---|
| Domain unit tests | `Packages/ProjectGoKit/Tests` | `swift test` on any Mac | Calendar/DST/time-zone handling, goal maths, water ledger + undo, streaks, summaries with missing data, planner limits, walk windows, achievements |
| App integration tests | `Tests/AppTests` | iOS Simulator via `xcodebuild test` | Saving and reloading the JSON logs (and a damaged file), Health mirroring without duplicates, retry after failure, import idempotence, reminder hours |
| UI tests | planned | Simulator | Onboarding, logging water, editing, theme change, navigation |
| Visual QA | planned | Revyl simulator | Screenshots of every screen in each theme, light/dark, SE and Pro Max sizes, largest Dynamic Type |
| Device checks | manual | real iPhone/Watch | See [[Remote Mac Setup]] checklist |

All tests use a fixed London calendar (it has DST) so results don't depend on the machine. Fixtures are synthetic and only exist in test targets.

Results are reported only after a run actually happened, with the commit SHA and simulator model.
