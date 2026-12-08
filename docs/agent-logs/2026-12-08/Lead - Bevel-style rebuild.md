---
type: handoff
date: 2026-12-08
tags: [handoff]
---

# Bevel-style rebuild

**Why:** the owner tested the simulator build and said it was bad overall: the look, the layout and the features. They want Bevel's level and chose the full scope, including an AI coach on their own key.

**What was done** (branch `feature/rebuild`, merged to `main`):

- Kit: `Scores/` covers SleepNight flattening, SleepScore, RecoveryScore, StrainScore and DailyBrief, with 14 tests.
- Health: reads sleep analysis, heart rate (one-minute averages), resting heart rate, HRV and date of birth. `ScoresStore` builds 14 days of scores.
- UI:
  - New palette and type: rounded numerals, cards and score rings.
  - Today is a dashboard, and each score has a detail screen.
  - Water is a ring now. Tabs are Today, Trends, Coach and You.
- Coach: `CoachClient` (raw HTTPS, API version 2026-10-21), `CoachStore`, and the key in the Keychain.
- Screenshot workflow: covers the new screens in dark and light.

**Open:**
- Real-device check of the scores and the first live coach request. Both need the owner.
- Widgets and the Watch still use the older layout. They compile against the new palette but weren't redesigned.

**Watch out:** preferences decode every key as optional now. Keep it that way when adding settings.
