---
type: handoff
date: 2026-12-08
tags: [handoff, motion]
---

# Motion pass

**Why:** the owner asked to "improve animation a bunch".

**What was done** (branch `feature/motion`, commit `dd67381`, draft [PR 1](https://github.com/bodhidwyer/project-go-ios/pull/1)):

- Audited every animation in the app. Most screens appeared all at once, numbers jumped, charts popped in and selections snapped.
- New springs in `Motion` (`fill`, `rise`, `glide`, `pop`, plus `stagger`) and a set of shared effects in `App/DesignSystem/MotionEffects.swift`: `.entrance(n)`, `RiseTransition`, `.drawsOn()` and `.plotDrawsOn()`, `CompletionPulse`, `.shine(in:)` and `.zoomSource(_:in:)`.
- Applied across Today, the score screens, Water, Trends, Streak, Achievements, Coach, Plan, onboarding and the widgets' numbers. [[motion-system]] has the screen-by-screen list.
- `motion.yml` films Debug runs on the simulator and pushes the clips to `qa-motion`. Debug builds take `-PGDemo zoom|days|water|trends|medal` to play scripted taps.
- Every changed Swift file parses cleanly with tree-sitter-swift. That catches syntax slips only, not type errors.

**Open:**
- Nothing here has compiled. GitHub Actions kept accepting jobs and then dropping them ("The job was not acquired by Runner of type hosted"), after refusing them that morning over billing. The owner has to fix billing or the spending limit.
- When runs work: `ios.yml` on `feature/motion` first (it includes the unbuilt polish fixes from `b9dbfbb`), then `motion.yml` and `screenshots.yml`. Watch every clip. Pull stills from them with ffmpeg if needed (`ffmpeg -i clip.mp4 -vf fps=4 frames/%03d.png`). Then `sim-build.yml`, fast-forward `main` and mark PR 1 ready.

**Watch out:**
- Shared files (`ScoreRing.swift`, `TrackBar.swift`, `Tokens.swift`) also compile into the widget and Watch targets. Anything new in them must default to off, which is why `fillsOnAppear` and `delay` default to `false` and `0`. `MotionEffects.swift` is app only, so don't call `.entrance` or `.shine` from a shared file.
- `.plotDrawsOn()` works through `chartPlotStyle`. A chart that sets its own `chartPlotStyle` closer to the `Chart` overrides the mask.
- Bars that grow from zero need a fixed y-domain, or the axis rescales around them. Every chart that grows has one.
- The water globe's state lives in its `TimelineView`, driven by `Rise` (a closed-form spring) and `Slosh`. Its `WaveFill` takes level and tilt as plain properties, and SwiftUI must not animate them as well, or the two motions fight.
- The zoom swipe-back bug on iOS 26.0 to 26.2 (FB21078443) is Apple's. If it turns up on a device, the fallback is to drop `.navigationTransition(.zoom)` on those versions only.
