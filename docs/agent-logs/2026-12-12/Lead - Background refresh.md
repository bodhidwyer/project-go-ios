---
type: handoff
date: 2026-12-12
tags: [handoff, stride, widgets, watch, healthkit, background]
---

# Background refresh for widgets and the Watch

**Why:** item 2 under Next in [[PROJECT_STATUS]]. Widgets and the Watch showed the morning's scores only after the iPhone app had been opened. The owner asked for the project to keep moving overnight, and this was the next item that didn't need them. Decision record: [[ADR-0007 Background refresh]].

## What changed

| File | Change |
|---|---|
| `Packages/ProjectGoKit/.../Calendar/RefreshSchedule.swift` | When to ask for the next refresh: an hour later in the day, 05:30 the next morning from 22:00. Tests in `RefreshScheduleTests` (daytime, late evening, after midnight, the 05:00 edge, the UK clocks going forward, custom hours). |
| `Sources/Stride/Data/Widgets/BackgroundRefresh.swift` | New. Books the `BGAppRefreshTask`, starts the Health observer and runs a refresh: StoreKit entitlements, steps, scores, then `WidgetBridge.publish` and a short wait for the Watch session. Only in the background, only with the phone unlocked. |
| `Sources/Stride/Data/HealthKit/HealthKitService.swift` | New `HealthUpdates`: an observer query on sleep with background delivery. Built outside any actor, because HealthKit calls it on its own queues. |
| `Sources/Stride/StrideApp.swift` | Builds the model and services in `init` and hands them to `BackgroundRefresh`, then handles `.backgroundTask(.appRefresh(...))`. |
| `Sources/Stride/Features/Root/RootView.swift` | Books the next refresh when the app goes to the background. |
| `Sources/Stride/Data/Widgets/WidgetBridge.swift` | Skips publishing a snapshot equal to the last one. |
| `Sources/Stride/Data/Watch/PhoneWatchLink.swift` | `waitUntilSent(timeout:)`. |
| `Sources/Stride/Features/Store/StoreService.swift` | `refreshEntitlements()` is now part of `PurchaseServicing`. |
| `Watch/WatchBackgroundRefresh.swift`, `ProjectGoWatchApp.swift`, `WatchLink.swift`, `WatchModel.swift` | The Watch books its own refreshes and applies the iPhone's latest context in the background. |
| `Info.plist` | `fetch` background mode and `BGTaskSchedulerPermittedIdentifiers`. |
| `Stride.entitlements`, `Stride.release.entitlements` | HealthKit background delivery. Not in `Stride.sideload.entitlements`. |

## Not verified

- None of this runs on the simulator. Background app refresh and HealthKit background delivery need a real iPhone, and the Watch side needs a real Watch with a Stride complication on the face.
- Whether xtool's App ID grants background delivery. If it does, the key could move into the sideload entitlements later.
