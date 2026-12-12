---
type: decision
status: accepted
date: 2026-12-08
tags: [decision, scores, widgets, watch, privacy]
---

# ADR-0005: Workouts, intensity and scores off the phone

## Context

The polish pass added three things that need a rule behind them: the workouts found in a day's heart rate, how hard each one was, and getting the morning's scores onto widgets and the Watch.

## Decision

**Workouts** come from minute heart rate, not from logged workouts, so a brisk walk counts even if nobody pressed start. A stretch counts when heart rate stays at or above 40% of heart rate reserve for at least 8 minutes, with dips of up to 4 minutes allowed inside it (`ActivitySessions` in ProjectGoKit).

**Intensity** uses the ACSM bands on average heart rate reserve: under 40% is light, 40 to 60% moderate, 60% and up vigorous. The first version used its own cut-offs and called a normal brisk walk "light", which a test caught.

**Scores leave the iPhone ready-made.** The Watch and the widgets can't work the scores out themselves: they'd need months of sleep, HRV and heart rate, and the Watch app only reads steps and water. So the iPhone sends the three numbers and the day's one-line read:

- to widgets in the app-group `WidgetSnapshot`, and
- to the Watch in `WatchSettings`, over WatchConnectivity's application context, which goes straight between the paired devices.

Both are stamped with the day they were made for. Widgets clear them when the snapshot rolls to a new day, and the Watch and complications ignore them unless `scoresDay` is today. A new day stays blank until the app has been opened, rather than showing yesterday's recovery as today's.

**Privacy.** Score values on Lock Screen widgets and Watch complications are marked `privacySensitive`, so they're hidden while the device is locked. Sample data never reaches widgets or the Watch: `WidgetBridge.publish` returns early in sample mode.

## Consequences

- Scores on widgets and the Watch lagged until the app ran each morning. Background refresh fixed that on 2026-12-12 ([[ADR-0007 Background refresh]]).
- Older snapshots and settings still decode, because every new field is optional. Tests cover both.
