---
type: product
status: active
updated: 2026-12-07
tags: [product, status]
---

# Feature matrix

Status key: **done** (implemented and covered by tests that have actually run), **built** (code written, not yet compiled or run), **planned**, **blocked**. As of CI run 47939388317 (commit `1d8a24a`) everything below compiles and every listed test passes. Rows stay at "built" until their screens are checked on a simulator.

"Ref" is whether GO Club has it, per the [[reference-audit]]: ✓ seen on the listing, ~ mentioned only, ✗ not in reference.

| Feature | Ref | Where | Our approach | APIs | Tests | Status |
|---|---|---|---|---|---|---|
| Today's steps, goal, % and remaining | ✓ | Today | Hero number + segmented track bar | HealthKit statistics | `GoalTests` | built |
| Distance, active energy, floors | ✓ | Today | Row of three; dash when no data | HealthKit | manual | built |
| Steps by hour | ✓ | Today | Swift Charts bars, current hour accented | HealthKit hourly stats | manual | built |
| Step history D/W/M/Y | ✓ | Steps | Period summaries with minimum-data rule | Swift Charts | `SummaryTests` | logic built, screen planned |
| Personal records | ~ | Insights | Best day, best week | none | `SummaryTests` | logic built, screen planned |
| Streaks + history | ✓ | Today, Streaks | Goal of the day, today stays open until midnight | none | `StreakTests` | logic built, detail screen planned |
| Goal changes without rewriting history | ✗ | Settings | `GoalHistory` | none | `GoalTests` | built |
| Water log, quick add, custom sizes | ✓ | Water | Serving chips + one-tap add | SwiftData | `HydrationLedgerTests`, `HydrationStoreTests` | built |
| Edit, delete, undo water | ~ | Water | Reversible ledger changes, undo bar | none | both suites | built |
| Animated bottle | ✓ | Water | Code-drawn bottle, live wave, Reduce Motion aware | SwiftUI | visual QA pending | built |
| ml / fl oz | ✓ | Settings | Store ml, convert at the edges | none | `GoalTests` | built |
| Water ↔ Apple Health | ~ | background | Sync identifier, import others' samples, retry queue | HealthKit | `HydrationStoreTests` | built |
| Water reminders | ✓ | Settings | Repeating local notifications in a window, prefix-replaced | UserNotifications | `FormattingTests` | built |
| Streak reminder | ~ | Settings | Evening nudge | UserNotifications | none | built (always fires; see [[Known Issues]]) |
| Onboarding | ✓ | first launch | 3 skippable steps, permission asked in context | none | UI test planned | built |
| Themes | ✓ premium | Settings | Night, Paper, Signal, Focus | none | snapshot QA pending | built |
| Haptics toggle | ✗ | Settings | Central `Haptics` | UIKit | none | built |
| Smart walking plan | ✓ premium | Plan | Rule-based, explained, 10%/week cap ([[ADR-0002 Rule-based walking planner]]) | none | `PlannerTests` | logic built, screen planned |
| Golden Hour / walk windows | ✓ premium | Today, Plan | Scored slots: sun, temp, rain, goal | WeatherKit, CoreLocation | `WalkWindowTests` | logic built; weather planned |
| Achievements | ✓ | Achievements | 12 badges, deterministic unlock dates | none | `AchievementTests` | logic built, screen planned |
| Insights (weekly/annual) | ✓ premium | Insights | Comparisons only with enough data | Swift Charts | `SummaryTests` | planned |
| Widgets (Home + Lock Screen) | ✓ | WidgetKit | Steps, water, combined, streak | WidgetKit, App Group | none | planned |
| Apple Watch app + complications | ✓ | watchOS | Native Watch layouts, quick water log | WatchConnectivity | none | planned |
| Siri / Shortcuts | ✓ | system | Check steps, log water, check goal | AppIntents | none | planned |
| Share cards | ✓ | share sheet | ImageRenderer, optional name | SwiftUI | none | planned |
| Weekly + annual recap | ✓ | Insights | Shorter recap when history is thin | none | none | planned |
| Alternate icons, iMessage stickers | ✓ | none | Only after core is solid | none | none | planned |
| Localisation | ✓ (15 langs) | none | English first, strings ready for catalogues | String Catalogs | none | planned |

Free for everyone: every row above. No paywall, ads or accounts.
