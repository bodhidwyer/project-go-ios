---
type: handoff
date: 2026-12-12
tags: [handoff, stride, plus, watch, build]
---

# Stride Plus: paywall, on-device AI and the last Plus features

**Why:** on 2026-12-09 the owner installed Stride, liked it, and asked for a better font, a free AI for the whole app, 50 more features with 25 behind a paywall, more animation, and more widget and Watch work. ChatGPT then built most of the 60 features on the PC ([[Lead - ChatGPT merge]]). This pass put Plus on sale and built what was still missing. On 2026-12-12 the owner chose monthly, yearly and lifetime pricing.

## What's in it

| Commit | What |
|---|---|
| `99964a6` | Geist for all text; SF Symbols stay on the system font |
| `9562182` | Paywall, `PlusAccess`, `PlusFeature`, `PlusLockedCard`, `.plusGated` |
| `6562d74` | `OnDeviceAI`, `AIWrittenText`, "Explain my score", streamed Coach replies |
| `d7ea6b5` | This week widget, `CelebrationBurst`, giant step count, `stride://plus` |
| `f46e919` | Route and pace history (`WalkRouteProviding` on `HealthKitService`) |
| `aa14fc8` | Private challenges (`ProjectGoKit/Challenges`, `ChallengeStore`) |
| `713f64a` | Heart-rate zone walks (`HeartRateZones`, `ZoneCoach`, `ZoneTally`, `Watch/ZoneWalk*`) |

## How the pieces fit

- **Products.** `StrideProducts` in `Features/Store/StoreService.swift`: `.plus.monthly` and `.plus.yearly` in one subscription group, `.plus.lifetime`, and the old `.supporter`, which still unlocks Plus but isn't sold. `PlusAccess` (on `FeatureServices`) answers `isUnlocked` and presents the paywall from anywhere with `present(_:)`.
- **Gating.** Plus screens check `services.plus.isUnlocked` and show `PlusLockedCard(feature:)` otherwise. Widgets and the Watch get `isPlus` through `WidgetSnapshot` and `WatchSettings`.
- **AI.** `OnDeviceAI.write(task:prompt:temperature:onUpdate:)` returns nil when the model isn't ready, and every caller has a plain fallback. Text is cached for the session in `AITextCache`. Nothing goes to a cloud model.
- **Zone walks.** `ZoneWalkWorkout` owns the HealthKit session off the main actor, behind a lock, and hands plain values to `ZoneWalkModel` on the main actor. The session ends from the delegate after `.stopped`, following Apple's sample. Step collection is off. The iPhone sends whole-number resting and maximum heart rate, so the Watch and the strain score agree on zones.
- **Challenges.** Links carry base64url JSON in `d`, capped at 1,024 characters, with names cleaned of control characters and ranges, dates and timestamps checked. Everything stays on the phone.

## State

- Green on GitHub's Macs: `75a4383` (run 48930569332), `aa14fc8` (run 48930571039) and `713f64a` (run 48956389665: 109 kit tests, 46 app tests, Watch built, no compiler warnings). Details in [[PROJECT_STATUS]].
- The owner's `~/run.sh` pulls `feature/stride-pro`. Keep it green: stage on `feature/stride-pro-next` and fast-forward.
- Not tried yet: screenshots of the new screens, the phone, a real Watch, App Store Connect products (see [[App Store submission pack]]).

## Next

1. Screenshots of the paywall, zone walks page, challenges and route history; fix what they show.
2. Install on the phone with `~/run.sh` and try the Debug Plus switch.
3. A real Watch run of a zone walk: check the taps, the end-of-walk save, and that no step samples appear in Health from Stride.
4. App Store Connect: create the three products, then run the `testflight` job.
