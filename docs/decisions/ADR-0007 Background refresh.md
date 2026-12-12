---
type: decision
status: accepted
date: 2026-12-12
tags: [decision, widgets, watch, healthkit, background]
---

# ADR-0007: Background refresh for widgets and the Watch

## Context

[[ADR-0005 Workouts, intensity and scores off the phone]] left one gap: scores on widgets and the Watch stayed blank each morning until the iPhone app was opened. The scores need months of Health data, so only the iPhone can work them out, and before this it only did so while open.

## Decision

The iPhone app refreshes in the background and publishes exactly what the open app would (`Data/Widgets/BackgroundRefresh.swift`). Two things wake it:

- **A background app refresh** (`BGAppRefreshTask`, id `dev.projectgo.stride.refresh`). It's booked each time the app goes to the background and again at the start of every run. In the day the earliest start is an hour later. From 22:00 to 05:00 it's 05:30 the next morning, because nothing new is worth showing until the night's sleep is saved (`RefreshSchedule` in ProjectGoKit, with tests). iOS picks the real time from how the phone is used.
- **Apple Health saving new sleep** (`HKObserverQuery` on sleep analysis with background delivery, `HealthUpdates` in `HealthKitService.swift`). That's usually the first moment the morning's scores exist. It needs the `com.apple.developer.healthkit.background-delivery` entitlement, which `Stride.entitlements` and `Stride.release.entitlements` have and the App Store profile grants. Phone builds left it out at first (`Stride.sideload.entitlements`), because xtool's App ID might not grant it. Since 2026-12-13 they sign with the team's development profile and `Stride.entitlements`, so they have it too ([[ADR-0008 Phone builds signed with the team's profile]]). Where it's missing, the request fails quietly and the hourly refresh still runs.

A run does nothing unless the app is in the background, the phone is unlocked (`isProtectedDataAvailable`; Health is unreadable while locked, and reading it then would blank the widgets), onboarding is done and sample data is off. It reloads StoreKit entitlements first, so a cold launch never tells widgets that Plus is locked. If the step read fails or iOS cancels the task, nothing is published.

`WidgetBridge.publish` now skips a snapshot equal to the last one, because the open app and a background run can produce the same numbers and background widget reloads count against a daily budget.

**The Watch** gets the new `WatchSettings` over the application context as before. `PhoneWatchLink.waitUntilSent` gives a freshly launched session up to 3 seconds to activate so the update leaves before iOS suspends the app. On the Watch, `WatchBackgroundRefresh` books its own refreshes on the same schedule and, when one runs (or watchOS wakes the app for Watch Connectivity), applies the latest context so complications update. `transferCurrentComplicationUserInfo` wasn't used: Apple says it doesn't work with WidgetKit complications.

## Consequences

- Widgets and the Watch should have the morning's scores soon after the night's sleep reaches Health, without opening the app. How soon is up to iOS and watchOS, and none of this can be seen on the simulator: it needs a real iPhone and Watch.
- A little more battery and background time, bounded by the system's own budgets.
- If Background App Refresh is off for Stride, only the Health wake-up remains, and on xtool builds nothing does. Opening the app still updates everything.
