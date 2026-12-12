---
type: design
status: active
updated: 2026-12-09
tags: [design, motion]
code: Sources/ProjectGo/DesignSystem/Tokens.swift, Sources/ProjectGo/DesignSystem/MotionEffects.swift
---

# Motion system

Motion tells you what just happened and where things came from. A screen arrives in reading order, a number counts to its value, a card opens into the screen it leads to. If an animation doesn't explain a change or answer a touch, it goes.

> [!note] Built and filmed
> Everything below has compiled and been filmed on the iPhone 18 Pro simulator (iOS 27.2). The clips were reviewed frame by frame, and [[Lead - motion review fixes]] lists what that turned up. Nothing has run on a device yet.

## Curves

All in `Motion` (`Sources/ProjectGo/DesignSystem/Tokens.swift`).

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

All in `Sources/ProjectGo/DesignSystem/MotionEffects.swift`, which only the app target compiles.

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
- **Trends.** The measure pill glides and the chart cross-fades to the new measure, whose bars grow in. (Morphing bars between measures kept the old colour until the end and then snapped, because Swift Charts doesn't blend gradient fills.) Bars grow from the baseline against a fixed scale, lines draw on, and changing period slides the chart left for earlier and right for later.
- **Streak.** The ring fills and the count runs up with it. The 12-week grid pops in cell by cell, diagonally. Past runs fill in order.
- **Achievements.** The earned count runs up, medals pop in group by group, and earned medals catch the light once. In the detail sheet the medal turns to face you.
- **Coach.** Your messages rise from the bottom right and the coach's from the bottom left. The typing dots hop in a wave.
- **Plan and onboarding.** Plan bars rise like a staircase and the day's track fills. Onboarding's three rings fill in turn, the text follows, and goal values roll as you step them.
- **Numbers** use `.contentTransition(.numericText())`, widgets included, so digits roll in the direction of change.

## When data lands late

Health data often arrives a second or two after a screen appears, more on a cold launch. Motion has to cope with that, not just with the first frame.

- **Loading isn't "no data".** Until the first load lands, nothing says there's no data. Two flags decide it: `ScoresStore.isFirstLoadPending(access:)` for scores and `ActivityStore.isFirstLoadPending` for steps. Meanwhile the rings show an empty track with no caption, the brief card and the past-streaks list hold grey placeholders, a score screen keeps its cards back, and the streak pill and stat tiles show a dash. Trends leaves out "No data for this period", and Today's steps, energy and vital cards leave their note lines blank. "No data" only appears once a load has finished and found nothing.
- **Rings keep their stagger.** `ScoreRing` only counts a fill as done once it has a real value, so scores that arrive late still fill one after another.
- **Numbers roll.** A count that changes after the screen is up (streak, badges, steps, distance, energy, vital tiles) animates on the change, with `.animation(_:value:)` next to its `CountingText` or numeric content transition.
- **Charts grow when their data arrives**, not when they appear empty. Trends bars wait for data before growing.
- **Heavy work stays off the main thread.** Scoring runs in a detached task, so arrivals and zooms keep animating while it works.

## Reduce Motion

Everything checks it. Movement becomes a short fade (0.2 s) or snaps. Rings and bars appear at their value, charts appear whole, and the globe holds still. The shine and pulse are skipped, and the medal and grid don't scale. Numeric content transitions stay, since the system already tones those down.

## Checking it

`motion.yml` builds a Debug app and films simulator clips to the `qa-motion` branch: launch on night and paper, zoom in and out, day switching, the water script, Trends, both score screens, Streak, Achievements and onboarding. Debug builds take `-PGDemo zoom|days|water|trends|medal`, which plays scripted taps (only with fixture data on). The Today scripts wait for the scores first. Fetch the clips with `git fetch origin qa-motion && git archive origin/qa-motion | tar -x`.

Cold launches on the CI runners take anywhere from 4 to 60 seconds, so the workflow doesn't guess. Debug builds write `tmp/pg-first-frame` in the app's container once the first screen is up, and each clip starts timing from that file. `screenshots.yml` waits for it the same way. The file is written on appear, and the simulator shows that frame two or three seconds later, so the clips allow for it. The first launch after install is worse (once 11 seconds of white after the marker), so both workflows launch the app once before they start.

The recordings have a variable frame rate: a frame is written only when the screen changes. A long gap between frame times in the middle of an animation means the main thread stalled. List them with `ffprobe -show_entries frame=pts_time`, and pull stills with `ffmpeg -vf fps=4`.

## Known issues

- On iOS 26, swiping back while a zoom is still animating can leave the source card blank (Apple FB21078443). Forum reports say the simulator doesn't show it and iOS 26.3 still had it; Apple has no workaround yet. Check it on the owner's phone.
- Picking another day on Today can hitch for up to half a second in the Debug build on the CI simulator. It did before the motion pass as well. It hasn't been profiled, and a Release build on a phone may not show it.
- A vertical scroll view can end up as narrow as its content. A score screen opened before the scores land holds only its ring, and its backdrop shrank to a stripe until the content column was given `.frame(maxWidth: .infinity)`. Keep that on any screen whose content can be narrower than the screen.
- The plot mask in `.plotDrawsOn()` goes through `chartPlotStyle`. If a chart sets its own `chartPlotStyle` closer to the `Chart`, that one wins and the chart won't draw on. None do today.
