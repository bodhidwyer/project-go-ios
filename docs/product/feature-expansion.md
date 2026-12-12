---
type: product
status: phased
updated: 2026-12-10
tags: [product, roadmap, plus]
---

# Stride feature expansion

This is the delivery plan for 60 additions to Stride: 35 free features and 25 Stride Plus features. Features move to built when their app behavior and privacy copy are implemented; platform-limited features also need their Xcode target built before they count as verified. Existing Stride features stay free.

## Phase 1: foundations

| # | Feature | Tier | State |
|---:|---|---|---|
| 1 | Geist type system with Dynamic Type scaling (replaced Avenir Next on 2026-12-12) | Free | Implemented |
| 2 | Apple Foundation Models on-device coach | Free | Implemented |
| 3 | Offline topic-based coaching tips | Free | Implemented |
| 4 | Coach availability and privacy status | Free | Implemented |
| 5 | One-tap focus for today's steps, water and next walk | Free | Built |
| 6 | Quiet hours for every reminder | Free | Built |
| 7 | Snooze a water reminder | Free | Built |
| 8 | Pause reminders for the rest of today | Free | Built |
| 9 | Custom Today dashboard order | Plus | Built |
| 10 | Saved dashboard layouts | Plus | Built |
| 11 | Weekly AI activity and recovery recap | Plus | Built |
| 12 | History-aware walking-plan targets | Free | Built |
| 13 | Travel and schedule-aware plan presets | Plus | Built |

## Phase 2: daily rhythm

| # | Feature | Tier | State |
|---:|---|---|---|
| 14 | Step goals by day of week | Free | Built |
| 15 | Rest-day and recovery-day scheduling | Free | Built |
| 16 | A configurable daily focus card | Free | Built |
| 17 | Wake-time based hydration reminder window | Free | Built |
| 18 | Custom reminder message and sound | Free | Built |
| 19 | Reminder pause for calendar events | Free | Built |
| 20 | A missed-day streak grace token earned by consistency | Free | Built |
| 21 | Save several walking plans | Plus | Built |
| 22 | Recovery-aware training blocks | Plus | Built |
| 23 | Adaptive hydration goal suggestions | Plus | Built |
| 24 | Sleep schedule and bedtime wind-down planner | Plus | Built |
| 25 | Coach-generated weekly habit experiment | Plus | Built |
| 26 | Custom walk intervals and pace targets | Free | Built (watchOS simulator build) |

## Phase 3: deeper insights

| # | Feature | Tier | State |
|---:|---|---|---|
| 27 | Monthly step and water calendars | Free | Built |
| 28 | Calendar annotations for travel and illness | Free | Built |
| 29 | Personal-record milestones and progress history | Free | Built |
| 30 | Compare this week with last week | Free | Built |
| 31 | Hydration timing view | Free | Built |
| 32 | Missing-data and Health permissions explainer | Free | Built |
| 33 | 90-day personal vital baselines | Plus | Built |
| 34 | Year-over-year comparisons | Plus | Built |
| 35 | Correlation explorer for sleep, movement and recovery | Plus | Built |
| 36 | Exportable PDF health and activity reports | Plus | Built |
| 37 | CSV export for personal records | Plus | Built |
| 38 | Long-range sleep-stage and duration trends | Plus | Built |
| 39 | Training-load and recovery calendar | Plus | Built |
| 40 | Monthly AI narrative with source metrics | Plus | Built |

## Phase 4: phone, widgets and Watch

| # | Feature | Tier | State |
|---:|---|---|---|
| 41 | Widget refresh schedule controls | Free | Built |
| 42 | Lock Screen hydration quick-add controls | Free | Built |
| 43 | Watch walk timer with haptic split cues | Free | Built (watchOS simulator build) |
| 44 | Watch hydration reminders | Free | Built |
| 45 | Shortcut to start a walk | Free | Built (Xcode build) |
| 46 | App Shortcuts for today's focus | Free | Built (Xcode build) |
| 47 | Custom widget metrics and layouts | Plus | Built |
| 48 | Expanded Lock Screen widget collection | Free | Built |
| 49 | More Watch complication layouts | Free | Built (watchOS simulator build) |
| 50 | Watch heart-rate-zone walk session | Plus | Built (watchOS simulator build; not yet on a real Watch) |
| 51 | Route and pace history from recorded walks | Plus | Built |

## Phase 5: personal touch and sharing

| # | Feature | Tier | State |
|---:|---|---|---|
| 52 | Choose which Today cards appear | Free | Built |
| 53 | More accessible chart labels and data tables | Free | Built |
| 54 | Share a basic weekly activity card | Free | Built |
| 55 | Local data backup and restore | Free | Built |
| 56 | Private challenge groups with opt-in metrics | Plus | Built |
| 57 | Compare against personal seasonal baselines | Plus | Built |
| 58 | Shareable advanced weekly and annual reports | Plus | Built |
| 59 | Long-term coach conversation library stored on device | Plus | Built |
| 60 | Premium widget appearance packs | Plus | Built |

The full delivery scope is 60 features: 35 free and 25 Plus. This roadmap stays open until every row is built and supported-device paths are verified.

## Delivery rules

- The on-device coach uses Apple's Foundation Models framework when the model is available. Stride never embeds a shared API key or sends health data to a cloud model.
- On-device model access depends on Apple Intelligence availability and model readiness. Quick tips remain available when the model cannot run.
- Stride Plus is sold monthly or yearly (auto-renewable, one subscription group) or as a lifetime purchase, the owner's choice on 2026-12-12. The older supporter purchase still unlocks it. Plus features check `PlusAccess.isUnlocked` and show `PlusLockedCard` otherwise. An item stays marked planned until it works end to end.
- Do not paywall existing features or access to a person's saved health history. Free features remain complete and useful.
- Widgets, Watch and shortcuts use the existing App Group and WatchConnectivity architecture. Keep health readings on device and make any sharing explicit.
- New UI follows the design tokens, Dynamic Type, VoiceOver, Reduce Motion and missing-data rules in the vault.
