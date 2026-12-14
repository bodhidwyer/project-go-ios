---
type: handoff
date: 2026-12-14
tags: [handoff, app-store, growth]
---

# Launch readiness pass

The owner asked for a study of the top 25 fitness apps on both stores, a comparison with Stride "in every aspect", the gaps closed, the app made ready for TestFlight and App Store review, and a growth plan. Branch `claude/project-thread-29shpr`, [PR 17](https://github.com/bodhidwyer/project-go-ios/pull/17) into `main`.

## Research

- Charts of 14 December 2026 (Appfigures, AppsHunter, AppBrain). Comparison doc: [Stride vs the top fitness apps](https://claude.ai/artifact/AWiKQwseMVZBUQ2RhAqkR2), summary in [[Competitor comparison 2026-12]].
- The biggest gap for a walking app was recording a walk from the phone. Then no rating prompt, no wide-screen layout (the iPhone Duo shipped on 23 October 2026 and close rivals already adapted), English only.

## Built

- Walk recorder: `Data/Walks/PhoneWalkWorkout.swift` (HealthKit session, route builder made with `seriesBuilder(for:)` so the route saves with `finishWorkout`, crash recovery), `Data/Walks/WalkRecorder.swift` (Core Location with `CLBackgroundActivitySession`, pauses, spoken splits, Live Activity looked up by id), `Features/Walk/`. Rules in ProjectGoKit `Walks/WalkTrack.swift`.
- Without Health (denied or unavailable) the walk still records GPS-only and says it wasn't saved.
- `ReviewPrompter` + `ReviewPromptPolicy`; `.sidebarAdaptable`; two Control Center controls; backup flags cleared; extension privacy manifests; `remote-notification` background mode removed.
- `screenshots.yml` appstore set and framing script; `ios.yml` export-only TestFlight path and `yymmddHHMM` build numbers.

## Decisions taken without the owner (easy to reverse)

- Backups back on for Stride's files. ChatGPT had excluded them; that lost plans and the water log on a new phone.
- Suggested Plus prices $4.99 / $29.99 with a 7-day trial / $69.99 lifetime, in the submission pack only. Nothing in code depends on them.

## Not verified

- Anything on a real device: a walk outside with the phone locked, spoken cues over music, the Live Activity, the route saved while locked (Apple's forums report a bug there), the Duo sidebar.

## Owner to do

Website live (PR 5 + Pages source), App Store Connect app and agreements, App Group on all three App IDs, the three IAPs, the four TestFlight secrets, EU trader status, copyright name. Details in [[App Store submission pack]].
