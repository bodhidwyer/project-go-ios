---
type: product
status: active
updated: 2026-12-14
tags: [product, status]
---

# Feature matrix

Status key: **done** (built, tests passed, and checked on a simulator screenshot), **built** (compiles and tests pass, not yet seen on screen), **planned**. As of test run 48031285135 and screenshot run 48031289436 (commit `931784a`, iPhone 18 Pro on iOS 27.2, Apple Watch Ultra 4). Nothing here has been tried on a real device yet.

"Ref" is whether GO Club has it, per the [[reference-audit]]: ✓ seen on the listing, ~ mentioned only, ✗ not in reference.

| Feature | Ref | Where | Our approach | APIs | Tests | Status |
|---|---|---|---|---|---|---|
| Record a walk on iPhone | Strava, AllTrails, Pedometer++ | Today, Tools, Control Center, Siri | HealthKit workout session on iPhone with GPS route, splits, spoken cues, pause, recovery after a crash; Live Activity with distance, pace and a timer that stops on pause | HealthKit `HKWorkoutSession`, `HKWorkoutRouteBuilder`, Core Location, AVSpeechSynthesizer, ActivityKit | `WalkTrackTests` | built (needs a real walk outside) |
| Rating prompt | all top 25 | after goals and walks | Three good moments, not in the first three days, at most twice a year | StoreKit `requestReview` | `ReviewPromptPolicyTests` | built |
| Sidebar on wide screens | Bevel, Gentler Streak | Root | `TabView` `.sidebarAdaptable`: tab bar on iPhone, sidebar on the iPhone Duo inner display and iPad | SwiftUI | manual | built (needs a Duo) |
| Control Center controls | few | Control Center, Lock Screen, Action button | Log water; record a walk | WidgetKit `ControlWidget` | manual | built (Xcode build only) |
| Sleep score and stages | Bevel | Today ring, Sleep detail | Duration, efficiency, deep and REM, consistency; stage chart and two-week bedtime chart | HealthKit sleep analysis | `SleepScoreTests` | done (fixtures) |
| Recovery score | Bevel | Today ring, Recovery detail | HRV and resting HR against own 30-day baseline, each charted against its usual range | HealthKit HRV, resting HR | `RecoveryScoreTests`, `ScoresStoreTests` | done (fixtures) |
| Strain score and heart zones | Bevel | Today ring, Strain detail | Banister TRIMP on minute heart rate; day chart coloured by zone | HealthKit heart rate | `StrainScoreTests` | done (fixtures) |
| Workouts found from heart rate | Bevel | Strain detail, Today timeline | Stretches above 40% of heart rate reserve, rated light, moderate or vigorous ([[ADR-0005 Workouts, intensity and scores off the phone]]) | HealthKit heart rate | `ActivitySessionTests`, `ScoresStoreTests` | done (fixtures) |
| Daily read and strain target | Bevel | Today | Rule-based from the scores | none | `DailyBriefTests` | done |
| AI coach | Bevel | Coach tab | Apple's on-device Foundation Models when available; local topic tips otherwise. Today's health summary is optional and never sent to a cloud model. | FoundationModels (iOS 26+), local rules | manual | built (needs a supported device to try) |
| Today's steps, goal, % and remaining | ✓ | Today | Steps card with capsule bar | HealthKit statistics | `GoalTests` | done |
| Look back at past days | Bevel | Today | Two-week day strip; every card follows the day picked | HealthKit | manual | done |
| Timeline of the day | Bevel | Today | Waking, drinks and activity in time order | none | manual | done |
| Distance, active energy, floors | ✓ | Today | Row of three; dash when no data | HealthKit | manual | done |
| Steps by hour | ✓ | Today | Running total against a pace line to the goal | HealthKit hourly stats | manual | done |
| Step history D/W/M/Y | ✓ | Steps | Period summaries with minimum-data rule | Swift Charts | `SummaryTests` | done (Insights) |
| Personal records | ~ | Insights | Best day, best week | none | `SummaryTests` | done |
| Streaks + history | ✓ | Today, Streaks | Goal of the day, today stays open until midnight | none | `StreakTests` | done |
| Goal changes without rewriting history | ✗ | Settings | `GoalHistory` | none | `GoalTests` | done |
| Water log, quick add, custom sizes | ✓ | Water | Serving chips + one-tap add | JSON file (`RecordFile`) | `HydrationLedgerTests`, `HydrationStoreTests` | done |
| Edit, delete, undo water | ~ | Water | Reversible ledger changes, undo bar | none | both suites | built |
| Animated water | ✓ | Water | Liquid globe with a moving surface, still with Reduce Motion. A drop falls in, a ripple spreads, the level rises on a spring and the surface sloshes | SwiftUI | `motion.yml` clips | done |
| Motion and transitions | ✗ | everywhere | Screens arrive in order, Today zooms into detail screens, selection glides, charts draw on, goals pulse, late data rolls and fills in ([[motion-system]]) | SwiftUI, Swift Charts | `motion.yml` clips, `LoadingStateTests` | done on simulator |
| ml / fl oz | ✓ | Settings | Store ml, convert at the edges | none | `GoalTests` | built |
| Water ↔ Apple Health | ~ | background | Sync identifier, import others' samples, retry queue | HealthKit | `HydrationStoreTests` | built |
| Water reminders | ✓ | Settings | Repeating local notifications in a window, prefix-replaced | UserNotifications | `FormattingTests` | built |
| Streak reminder | ~ | Settings | Evening nudge | UserNotifications | none | built (skips days the goal is met) |
| Onboarding | ✓ | first launch | 3 skippable pages, Health asked for on the last, sample data in test builds | none | screenshot QA | done |
| Light and dark | ✓ premium | Settings | One look in both; follows the system or set by hand | none | screenshot QA | done (contrast measured) |
| Haptics toggle | ✗ | Settings | Central `Haptics` | UIKit | none | built |
| Smart walking plan | ✓ premium | Plan | Rule-based, explained, 10%/week cap ([[ADR-0002 Rule-based walking planner]]) | none | `PlannerTests` | done |
| Golden Hour / walk windows | ✓ premium | Today, Plan | Scored slots: sun, temp, rain, goal | WeatherKit, CoreLocation | `WalkWindowTests` | done (sun times on device; forecast needs WeatherKit team) |
| Achievements | ✓ | Achievements | 12 medals in four groups, dates worked out from history | none | `AchievementTests` | done |
| Trends | ✓ premium | Trends tab | Ten measures by week, month and year, including sleep duration and stages; comparisons only with enough data | Swift Charts | `SummaryTests` | built; annual sleep history loads 13 months |
| Widgets (Home + Lock Screen) | ✓ | WidgetKit | Dedicated Steps and Water widgets plus combined Steps + Sips in small, medium, large, and Lock Screen sizes; water quick-add; configurable stat strip; Plus color packs | WidgetKit, App Group, App Intents | `WidgetSnapshotTests` | built with xtool; visual QA pending |
| Apple Watch app + complications | ✓ | watchOS | Pages for scores, steps and water; quick water log; Recovery complication | WatchConnectivity | `WidgetSnapshotTests` | done (simulator) |
| Siri / Shortcuts | ✓ | system | Check steps, log water, check goal | AppIntents | none | built |
| Share cards | ✓ | share sheet | ImageRenderer, with the day's scores or the week's averages | SwiftUI | none | done |
| Weekly + annual recap | ✓ | Insights | Shorter recap when history is thin | none | none | done |
| App icon | ✓ | all | Stride "S" mark from the owner's vector, light, dark and tinted, plus the launch logo (`tools/icon/make-stride-icons.py`). The Watch keeps the ring icon for now | none | none | built |
| Install from Windows with xtool | ✗ | iPhone | Swift package built by xtool in WSL, with the widget and share extensions, installed through Apple's phone service on Windows (usbipd as a fallback). Phone builds leave out NFC and WeatherKit until they're ticked on xtool's App ID ([[ADR-0006 A Swift package for xtool]], [[Lead - Phone install through Windows]]) | xtool, Apple Devices, WSL mirrored networking | `package` job in `ios.yml` | on the owner's iPhone (`a55802b`, 2026-12-12) |
| System features (Tools and AR tabs) | ✗ | Tools, AR, You | Push test, StoreKit 2 Plus purchase, map, camera, photo picker, Face ID lock, Keychain, Bluetooth scan, NFC read, on-device image classifier, AR placement. Each behind a protocol in `Features/<Name>/` | UserNotifications, StoreKit, MapKit, AVFoundation, PhotosUI, LocalAuthentication, CoreBluetooth, CoreNFC, Vision, ARKit | fakes in `Tests/StrideTests` | built (tests pass, not yet on screen) |
| Live Activity, status widget, share extension | ✗ | Lock Screen, Home Screen, share sheet | `StrideWidgets` and `StrideShare` extensions, shared code in `StrideShared` | ActivityKit, WidgetKit, Social | none | built (tests pass, not yet on screen) |
| TestFlight upload | ✗ | CI | `testflight` input on `ios.yml`: archive, App Store signing with an API key, upload ([[App Store release]]) | xcodebuild | none | written, not run (needs the owner's secrets) |
| Stride Plus paywall | ✗ | Paywall sheet, Plus links | Monthly and yearly subscriptions plus lifetime behind one paywall; yearly marked Most popular; free trial offered when the product has one; the old supporter purchase still unlocks Plus. `PlusAccess` gates the 25 Plus features | StoreKit 2 | none | built (green on CI; products not yet in App Store Connect) |
| Apple Intelligence write-ups | ✗ | Today brief, Coach, score pages, weekly recap | `OnDeviceAI` streams text from Apple's on-device model; every spot has a plain fallback. Today's read only uses Health data when the coach summary switch is on | FoundationModels | none | built (needs a supported device to see) |
| This week widget | ✗ | Home Screen (medium, large) | Seven-day step bars, goal line, scores and streak; blurred with a lock and a link to the paywall without Plus | WidgetKit, App Group | none | built |
| Route and pace history | ✗ | Insights | Walks and hikes recorded by Apple Watch or Fitness, with the route on a map and pace over time, read from Health | HealthKit workout routes, MapKit, Swift Charts | none | built |
| Private step challenges | ✗ | Insights, links | Challenges and progress shared as `stride://challenge` links with a capped, checked payload; no server | none | `ChallengeTests` | built |
| Heart-rate zone walks | ✗ | Watch, Plan | Walking workout on the Watch with live heart rate and taps when you drift out of the target zone; zones from heart rate reserve, sent by the iPhone; saves to Health as a workout without step samples | HealthKit workout session | `HeartRateZoneTests` | built (not yet on a real Watch) |
| Background refresh for widgets and Watch | ✗ | Widgets, watch face | Hourly background app refresh (05:30 the next morning after 22:00) and a wake-up when Apple Health saves new sleep; the Watch applies the iPhone's latest scores in its own background refresh ([[ADR-0007 Background refresh]]) | BackgroundTasks, HealthKit background delivery, WatchKit | `RefreshScheduleTests` | built; needs a real iPhone and Watch |
| Alternate icons, iMessage stickers | ✓ | none | Only after core is solid | none | none | planned |
| Localisation | ✓ (15 langs) | none | English first, strings ready for catalogues | String Catalogs | none | planned |

Existing features remain free. New features ship in five phases: 35 free and 25 Plus additions in [[feature-expansion]]. All 25 Plus features are built and gated by `PlusAccess`. Stride Plus sells monthly, yearly or lifetime, and the products still need their App Store Connect records before release. The Watch app and complications build on GitHub's Macs; nothing on the Watch has been tried on a real Watch yet.
