---
type: product
status: active
updated: 2026-12-08
tags: [product, status]
---

# Feature matrix

Status key: **done** (built, tests passed, and checked on a simulator screenshot), **built** (compiles and tests pass, not yet seen on screen), **planned**. As of CI run 47954596972 and screenshot run 47954593337 (commit `f78656b`). Nothing here has been tried on a real device yet.

"Ref" is whether GO Club has it, per the [[reference-audit]]: ✓ seen on the listing, ~ mentioned only, ✗ not in reference.

| Feature | Ref | Where | Our approach | APIs | Tests | Status |
|---|---|---|---|---|---|---|
| Sleep score and stages | Bevel | Today ring, Sleep detail | Duration, efficiency, deep and REM, consistency | HealthKit sleep analysis | `SleepScoreTests` | done (fixtures) |
| Recovery score | Bevel | Today ring, Recovery detail | HRV and resting HR against own 30-day baseline | HealthKit HRV, resting HR | `RecoveryScoreTests` | done (fixtures) |
| Strain score and heart zones | Bevel | Today ring, Strain detail | Banister TRIMP on minute heart rate | HealthKit heart rate | `StrainScoreTests` | done (fixtures) |
| Daily read and strain target | Bevel | Today | Rule-based from the scores | none | `DailyBriefTests` | done |
| AI coach | Bevel | Coach tab | Claude API on the owner's key, opt-in health summary | URLSession, Keychain | manual | built (needs a key to try) |
| Today's steps, goal, % and remaining | ✓ | Today | Steps card with capsule bar | HealthKit statistics | `GoalTests` | done |
| Distance, active energy, floors | ✓ | Today | Row of three; dash when no data | HealthKit | manual | done |
| Steps by hour | ✓ | Today | Swift Charts bars, current hour accented | HealthKit hourly stats | manual | done |
| Step history D/W/M/Y | ✓ | Steps | Period summaries with minimum-data rule | Swift Charts | `SummaryTests` | done (Insights) |
| Personal records | ~ | Insights | Best day, best week | none | `SummaryTests` | done |
| Streaks + history | ✓ | Today, Streaks | Goal of the day, today stays open until midnight | none | `StreakTests` | done |
| Goal changes without rewriting history | ✗ | Settings | `GoalHistory` | none | `GoalTests` | done |
| Water log, quick add, custom sizes | ✓ | Water | Serving chips + one-tap add | SwiftData | `HydrationLedgerTests`, `HydrationStoreTests` | done |
| Edit, delete, undo water | ~ | Water | Reversible ledger changes, undo bar | none | both suites | built |
| Animated bottle | ✓ | Water | Code-drawn bottle, live wave, Reduce Motion aware | SwiftUI | visual QA pending | done |
| ml / fl oz | ✓ | Settings | Store ml, convert at the edges | none | `GoalTests` | built |
| Water ↔ Apple Health | ~ | background | Sync identifier, import others' samples, retry queue | HealthKit | `HydrationStoreTests` | built |
| Water reminders | ✓ | Settings | Repeating local notifications in a window, prefix-replaced | UserNotifications | `FormattingTests` | built |
| Streak reminder | ~ | Settings | Evening nudge | UserNotifications | none | built (skips days the goal is met) |
| Onboarding | ✓ | first launch | 3 skippable steps, permission asked in context | none | UI test planned | built |
| Themes | ✓ premium | Settings | Night, Paper, Signal, Focus | none | snapshot QA pending | done (contrast measured) |
| Haptics toggle | ✗ | Settings | Central `Haptics` | UIKit | none | built |
| Smart walking plan | ✓ premium | Plan | Rule-based, explained, 10%/week cap ([[ADR-0002 Rule-based walking planner]]) | none | `PlannerTests` | done |
| Golden Hour / walk windows | ✓ premium | Today, Plan | Scored slots: sun, temp, rain, goal | WeatherKit, CoreLocation | `WalkWindowTests` | done (sun times on device; forecast needs WeatherKit team) |
| Achievements | ✓ | Achievements | 12 badges, deterministic unlock dates | none | `AchievementTests` | done |
| Insights (weekly/annual) | ✓ premium | Insights | Comparisons only with enough data | Swift Charts | `SummaryTests` | done |
| Widgets (Home + Lock Screen) | ✓ | WidgetKit | Steps, water, combined, streak | WidgetKit, App Group | none | built |
| Apple Watch app + complications | ✓ | watchOS | Native Watch layouts, quick water log | WatchConnectivity | none | built |
| Siri / Shortcuts | ✓ | system | Check steps, log water, check goal | AppIntents | none | built |
| Share cards | ✓ | share sheet | ImageRenderer, optional name | SwiftUI | none | done |
| Weekly + annual recap | ✓ | Insights | Shorter recap when history is thin | none | none | done |
| Alternate icons, iMessage stickers | ✓ | none | Only after core is solid | none | none | planned |
| Localisation | ✓ (15 langs) | none | English first, strings ready for catalogues | String Catalogs | none | planned |

Free for everyone: every row above. No paywall, ads or accounts.
