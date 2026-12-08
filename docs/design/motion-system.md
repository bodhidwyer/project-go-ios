---
type: design
status: active
updated: 2026-12-08
tags: [design, motion]
code: App/DesignSystem/Tokens.swift, App/DesignSystem/MotionEffects.swift
---

# Motion system

Motion tells you what just happened and where things came from. A screen arrives in reading order, a number counts to its value, a card opens into the screen it leads to. If an animation doesn't explain a change or answer a touch, it goes.

> [!warning] Not built yet
> The motion pass (branch `feature/motion`, commit `dd67381`) hasn't compiled or been filmed. GitHub Actions stopped starting macOS jobs on 2026-12-08. Treat everything below as the design until `ios.yml` and `motion.yml` have run on it.

## Curves

All in `Motion` (`App/DesignSystem/Tokens.swift`).

| Name | Definition | Used for |
|---|---|---|
| `settle` | spring 0.55, damping 0.86 | Data changing in place: bars, undo bar, water rows |
| `press` | spring 0.25, damping 0.7 | Button and chip press, goal steppers |
| `swap` | ease in-out 0.28 s | Content replaced in place: onboarding pages, "Show all" |
| `fill` | spring 1.1, damping 0.88 | Rings, capsules and big numbers filling from empty |
| `rise` | spring 0.62, damping 0.84 | Cards and sections arriving, chart bars growing |
| `glide` | spring 0.4, damping 0.8 | A selection moving between options |
| `pop` | spring 0.45, damping 0.62 | Small things landing: medals, ticks, grid cells |

`pop` is the only curve with a visible bounce. `Motion.stagger(index)` gives the start delay for the nth item in a cascade (0.05 s apart, capped at 0.45 s so the bottom of a long screen doesn't wait).

## Building blocks

All in `App/DesignSystem/MotionEffects.swift`, which only the app target compiles.

- `.entrance(n)` plays once, the first time a view appears. The view fades in while rising 18 pt, `n` steps into the cascade. `.entrance(n, style: .pop)` grows from 55% instead, for medals and tiles. Coming back to a screen doesn't replay it.
- `.transition(.rise)` is the default for things inserted later (water log rows, streak runs, the "Connected" label). `RiseTransition` takes a distance, a starting scale and an anchor, so coach bubbles can grow out of their own corner.
- `.drawsOn()` uncovers a view from the leading edge behind a soft 44 pt front. `.plotDrawsOn()` does the same to a chart's plot only, so the axes are there from the start and the data draws across them.
- `CompletionPulse` sends two rings out from a shape when its count goes up. Used for goals.
- `.shine(in:)` sweeps one band of light across a view. Used on earned medals.
- `.zoomSource(_:in:)` marks where a zoom transition starts. It does nothing without a namespace, so the same card works on Today (which zooms) and elsewhere (which doesn't).

Shared components that widgets also compile (`ScoreRing`, `ProgressCapsule`, `TrackBar`) take `delay` and `fillsOnAppear` arguments that default to off. Widgets draw a single frame and would otherwise show empty bars.

## Screen by screen

- **Today.** Sections arrive top to bottom. The Sleep, Recovery and Strain rings fill 0.12 s apart. Tapping a ring, the water card, the walk card or the streak pill zooms into its screen, and swiping back shrinks it into the card. The day strip has a glass pill that glides to the picked day, and each day's mini ring fills in turn. Steps by hour draw on. Heart zone bars grow in.
- **Score detail.** The big ring fills as the zoom settles, then cards rise in. The sleep stage timeline, the HRV and resting heart rate lines and the zoned heart rate chart draw on. The bedtime bars start as slivers at bedtime and grow down to wake time. History bars grow, and stage, zone and contributor capsules fill one after another.
- **Water.** The globe runs on one clock (`TimelineView`). On each drink a drop falls into the globe, a ripple spreads from where it lands, the level rises on a spring with a slight overshoot, and the surface sloshes and settles over about three seconds. At rest it drops to 30 fps. The serving pill glides between sizes, and new log rows rise in.
- **Goal reached.** The steps card shows a checkmark that pops in. The water card and the globe send out a pulse, and the success haptic plays when the drop lands.
- **Trends.** The measure pill glides. Bars grow from the baseline against a fixed scale, lines draw on, and changing period slides the chart left for earlier and right for later.
- **Streak.** The ring fills and the count runs up with it. The 12-week grid pops in cell by cell, diagonally. Past runs fill in order.
- **Achievements.** The earned count runs up, medals pop in group by group, and earned medals catch the light once. In the detail sheet the medal turns to face you.
- **Coach.** Your messages rise from the bottom right and the coach's from the bottom left. The typing dots hop in a wave.
- **Plan and onboarding.** Plan bars rise like a staircase and the day's track fills. Onboarding's three rings fill in turn, the text follows, and goal values roll as you step them.
- **Numbers** use `.contentTransition(.numericText())`, widgets included, so digits roll in the direction of change.

## Reduce Motion

Everything checks it. Movement becomes a short fade (0.2 s) or snaps. Rings and bars appear at their value, charts appear whole, and the globe holds still. The shine and pulse are skipped, and the medal and grid don't scale. Numeric content transitions stay, since the system already tones those down.

## Checking it

`motion.yml` builds a Debug app and films simulator clips to the `qa-motion` branch: launch on night and paper, zoom in and out, day switching, the water script, Trends, both score screens, Streak, Achievements and onboarding. Debug builds take `-PGDemo zoom|days|water|trends|medal`, which plays scripted taps (only with fixture data on). Fetch the clips with `git fetch origin qa-motion && git archive origin/qa-motion | tar -x`.

## Known issues

- On iOS 26.0 to 26.2 an interactive swipe back from a zoom can leave the source card blank (Apple FB21078443). Not seen yet, because nothing has run on a device.
- The plot mask in `.plotDrawsOn()` goes through `chartPlotStyle`. If a chart sets its own `chartPlotStyle` closer to the `Chart`, that one wins and the chart won't draw on. None do today.
