---
type: status
updated: 2026-12-08
tags: [status]
---

# Project status

**Milestones:** 0 to 3 done (foundation, main experience, platform extras). Remaining: real-device testing, App Store prep, the product film polish.

## Works, verified

Latest green test run: [47954596972](https://github.com/bodhidwyer/project-go-ios/actions/runs/47954596972) on commit `f78656b`, 2026-12-08. macOS 15 runner, Xcode 16.4, Swift 6.1.2 (Swift 6 mode, complete concurrency checking), iPhone SE (3rd generation) simulator.

- ProjectGoKit: 65 of 65 tests passed.
- App tests: 19 of 19 passed (hydration store, plan store, widget snapshot and queue, streak reminder dates, formatting).
- iPhone app, widget extension, Watch app and Watch complications all build. The Watch app is embedded in the iPhone app.

Visual QA: screenshot run [47954593337](https://github.com/bodhidwyer/project-go-ios/actions/runs/47954593337) on `f78656b`, iPhone 16 Pro simulator, iOS 26.2, Debug build with fixture data. Every tab in all four themes, plus Streak, Achievements and Recap. Copies in [[QA 2026-12-08]] and on the `qa-screenshots` branch.

## Found and fixed by visual QA

- Launch crash: notification callbacks inherited main-actor isolation and Swift 6 trapped at runtime. Unit tests never hit this path.
- Signal theme: pastel accents vanished on its light sheet. Added sheet variants.
- Insights: week axis showed repeated day numbers; bars didn't span the period.
- Contrast: Signal highlight and Paper water blue raised to pass WCAG (see [[Known Issues]]).

## Not verified

- Anything on a real iPhone or Watch: HealthKit permissions, real step data, widgets on a Home Screen, Siri phrases, complications. Needs a device and an Apple Developer team.
- WeatherKit: needs the capability on a paid Apple Developer team. Without it the app falls back to sun times only, which is by design.
- Watch app screens: built, not yet screenshotted.

## Next

1. Run on the owner's iPhone (needs Apple Developer membership, $99/year, owner's call).
2. Watch icon and Watch screenshots (add a watch simulator step).
3. Product film: first cut done (`video/`, 60 s, 1080 × 1920). Refresh it after device testing.

## Decisions

- Mac route: GitHub Actions for builds, tests and screenshots. Revyl kept as an option for interactive testing (owner's choice, 2026-12-07).
- [[ADR-0001 XcodeGen and a domain package]]
- [[ADR-0002 Rule-based walking planner]]
- [[ADR-0003 Shared state for widgets, Siri and Watch]]
