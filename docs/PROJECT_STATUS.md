---
type: status
updated: 2026-12-08
tags: [status]
---

# Project status

**Milestones:** 0 to 3 done. Milestone 4, the rebuild in Bevel's style (scores, new look, coach), is done on simulator. Remaining: real-device testing, App Store prep, film refresh.

## Works, verified

Latest green test run: [47992821943](https://github.com/bodhidwyer/project-go-ios/actions/runs/47992821943) on commit `936e23a`, 2026-12-08. macOS 15 runner, Xcode 16.4, Swift 6.1.2 (Swift 6 mode), iPhone SE (3rd generation) simulator.

- ProjectGoKit: 79 of 79 tests passed, including 14 new score tests (sleep, recovery, strain, daily brief).
- App tests: 19 of 19 passed.
- iPhone app, widgets, Watch app and complications all build.

Visual QA: screenshot run [47992825018](https://github.com/bodhidwyer/project-go-ios/actions/runs/47992825018) on `936e23a`, iPhone 16 Pro simulator, iOS 26.2, Debug build with fixture data. Today, Sleep, Recovery, Strain, Water, Plan, Trends, Coach and You in dark and light, plus Streak, Achievements and Recap. Picks in [[QA rebuild 2026-12-08]].

## Liquid Glass (2026-12-08)

Builds now run on GitHub's `xcode-27` runner (macOS 27, Xcode 27.1, iOS 27 SDK), and the minimum is iOS 26 and watchOS 26. Green test run [48012514767](https://github.com/bodhidwyer/project-go-ios/actions/runs/48012514767) and screenshot run [48012517704](https://github.com/bodhidwyer/project-go-ios/actions/runs/48012517704) on `1c62c20`, iPhone 18 Pro simulator, iOS 27.2.

- The tab bar, navigation bars and sheets are system glass. The tab bar shrinks on scroll, and on iOS 27 Coach sits apart as a prominent tab.
- Cards, buttons, chips, the streak pill and the coach input all use `glassEffect`, through `glassSurface` in `App/DesignSystem/Glass.swift`.
- Every screen has a soft tinted backdrop (`AmbientBackdrop`), so the glass has colour behind it to bend. It switches off with Reduce Transparency.
- The screenshot workflow skips two-screen iPhone simulators, because simctl can't choose a display for them.

## Rebuild (2026-12-08)

The owner found the first build generic and asked for Bevel's level. What changed:

- Today is a score dashboard: Sleep, Recovery and Strain rings, a plain-language read of the day, then steps, water, energy, vitals and the next walk. Each ring opens a detail screen with history and what went into the number. See [[ADR-0004 Scores and the AI coach]].
- AI coach tab using the owner's Claude API key (Keychain), with opt-in sharing of today's numbers.
- One look in light and dark instead of four themes. Four tabs instead of five.
- Water is a ring now, not a bottle, and progress bars are plain capsules.

## Found and fixed by visual QA

- Sleep stage timeline drew thin lines instead of blocks. Redrawn by hand.
- Earlier: launch crash from main-actor callbacks, theme contrast, Insights axis (see git history and [[QA 2026-12-08]]).

## Not verified

- Anything on a real iPhone or Watch: HealthKit permissions, real step data, widgets on a Home Screen, Siri phrases, complications. Needs a device and an Apple Developer team.
- WeatherKit: needs the capability on a paid Apple Developer team. Without it the app falls back to sun times only, which is by design.
- Sleep, recovery and strain on real nights and workouts. The fixtures prove the screens work, not that the numbers match how someone feels.
- The coach against the live API. It needs the owner's key, and no request has been sent yet.

## Next

1. Run on the owner's iPhone (needs Apple Developer membership, $99/year, owner's call).
2. Watch icon and Watch screenshots (add a watch simulator step).
3. Product film: first cut done (`video/`, 60 s, 1080 × 1920). Refresh it after device testing.

## Decisions

- Mac route: GitHub Actions for builds, tests and screenshots. Revyl kept as an option for interactive testing (owner's choice, 2026-12-07).
- [[ADR-0001 XcodeGen and a domain package]]
- [[ADR-0002 Rule-based walking planner]]
- [[ADR-0003 Shared state for widgets, Siri and Watch]]
