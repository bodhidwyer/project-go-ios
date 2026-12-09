---
type: handoff
date: 2026-12-09
tags: [handoff, motion]
---

# Motion pass: build, film and fix

**Why:** the motion pass from [[Lead - motion pass]] had never compiled. GitHub stopped running Mac jobs over billing, and the owner made the repo public on 2026-12-09 so the standard runners are free.

**What was done** (branch `feature/motion`, [PR 1](https://github.com/bodhidwyer/project-go-ios/pull/1)):

- First build of the motion pass: `05be2ca` passed [48226525838](https://github.com/bodhidwyer/project-go-ios/actions/runs/48226525838), 90 kit tests and 32 app tests, Watch built, no warnings.
- Filmed it with `motion.yml` and went through every clip frame by frame, three rounds in all. Findings and fixes:
  - Scoring ran on the main actor and froze Today for about a second at launch. It now runs in a detached task (`ScoresStore.score`), and a refresh that finishes after a newer one is dropped.
  - Rings filled together when scores landed after the screen appeared. `ScoreRing` now keeps its stagger for the first real value.
  - Counts jumped when data landed late. The streak count, streak stats, achievement count, step count, distance, active energy and vital tiles now roll, and the streak grid colours in with a sweep.
  - The zoom demo stopped after its first push, because its `.task` sat on the scroll view that the push hides. It's on the navigation stack now.
  - Switching measure in Trends morphed the bars but kept the old colour until they settled, then snapped. Each measure gets its own chart now, which cross-fades in and grows. Bars that arrive after the chart appears grow as well.
  - While the first load ran, screens said there was nothing: "No data" under the rings, a brief telling Watch wearers to wear a Watch, "No data for this period" on Trends, "Reach 8,000 steps today to start a streak" on Streak, and "No floors recorded" on Today. Two flags now separate waiting from empty, `ScoresStore.isFirstLoadPending(access:)` and `ActivityStore.isFirstLoadPending`, and every one of those lines waits for them.
  - A score screen opened before its data held only the ring. That made its scroll view as narrow as the ring, so on the paper theme the backdrop showed as a grey stripe down the middle. The content column is full width now.
  - Returning users saw the "Connect Apple Health" card flash at launch while access was checked again. `ActivityStore` now starts from `HealthKitService.lastKnownAccess`.
- Cold launches on the runners take anywhere from 4 to 60 seconds, so fixed sleeps filmed white launch screens. Debug builds now write `tmp/pg-first-frame` when the first screen appears, and `motion.yml` and `screenshots.yml` wait for it. The simulator shows that frame two or three seconds after the file appears, and the first launch after install can take 11 seconds more, so both workflows now launch the app once before they start.

**Verified:**
- `a8deaf7`, first round of fixes: test run [48231176745](https://github.com/bodhidwyer/project-go-ios/actions/runs/48231176745) passed, 90 kit tests and 32 app tests. Clips [48231179143](https://github.com/bodhidwyer/project-go-ios/actions/runs/48231179143) showed the zoom demo running all three pushes, the rings staggering and the counts rolling.
- `4a44bf9`, second round: test run [48235156240](https://github.com/bodhidwyer/project-go-ios/actions/runs/48235156240) passed, 90 kit tests and 32 app tests. Clips [48235159111](https://github.com/bodhidwyer/project-go-ios/actions/runs/48235159111) showed the loading state on Today and the score screens, and turned up the third round.
- `a909372`, third round: test run [48238448761](https://github.com/bodhidwyer/project-go-ios/actions/runs/48238448761) passed 90 of 90 kit tests and 35 of 35 app tests, the Watch app built, no compiler warnings. Clips [48238451723](https://github.com/bodhidwyer/project-go-ios/actions/runs/48238451723), iPhone 18 Pro simulator on iOS 27.2: while Today, Trends, Streak and the score screens load, nothing on screen says there's no data. Today's energy and vital cards sit below the part that's filmed, so their loading lines are only checked in code. The paper Sleep screen's backdrop is even across its width, and the launch clip shows the whole arrival. Simulator app [48238517922](https://github.com/bodhidwyer/project-go-ios/actions/runs/48238517922).
- `1b26bf5`, the same app code with a longer screenshot job: screenshots [48243856330](https://github.com/bodhidwyer/project-go-ios/actions/runs/48243856330) on the iPhone 18 Pro simulator (iOS 27.2) and Apple Watch Ultra 4 (49 mm). All 40 show the settled screens in both themes, and Today's energy and vital cards have their values and notes. The first try, [48238454480](https://github.com/bodhidwyer/project-go-ios/actions/runs/48238454480), hit its 40-minute limit on a slow runner before it could publish.

**Watch out:**
- `ScoresStore.score` must stay `nonisolated` and pure. It gets everything through `Readings` and returns `Scored`. Nested types of the `@MainActor` store aren't main-actor isolated, which is what lets it build `Day` values off the main thread.
- Any screen that can say "no data" should check the store's `isFirstLoadPending` first. `LoadingStateTests` pins down when each flag clears.
- Swift Charts doesn't interpolate gradient fills. Changing a chart's colour scheme in place snaps at the end of the animation, so give the chart a new identity instead.
- Today's day switch can still hitch for up to half a second in the Debug build on CI. It did before the motion pass too, and nobody has profiled it on a device.
