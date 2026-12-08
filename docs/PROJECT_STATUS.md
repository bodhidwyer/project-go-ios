---
type: status
updated: 2026-12-08
tags: [status]
---

# Project status

**Milestones:** 0 to 3 done. Milestone 4, the rebuild in Bevel's style (scores, new look, coach), is done on simulator, and the polish pass on top of it is merged. Remaining: one branch of fixes waiting for a build, real-device testing, App Store prep, film refresh.

## Latest verified build

Commit `931784a`, merged to `main` on 2026-12-08.

- Test run [48031285135](https://github.com/bodhidwyer/project-go-ios/actions/runs/48031285135) on the `xcode-27` runner (macOS 27, Xcode 27.1, Swift 6.4): 85 of 85 kit tests and 31 of 31 app tests passed, and the Watch app built.
- Screenshot run [48031289436](https://github.com/bodhidwyer/project-go-ios/actions/runs/48031289436): iPhone 18 Pro simulator on iOS 27.2 and Apple Watch Ultra 4 (49 mm), Debug build with fixture data. Reviewed in [[QA polish 2026-12-08]].
- Simulator app [48031293998](https://github.com/bodhidwyer/project-go-ios/actions/runs/48031293998), pushed to the `sim-build` branch.

## Waiting for a build

Commit `b9dbfbb` on `feature/polish` fixes what the third screenshot review found. It hasn't compiled yet. On 2026-12-08 at 10:00 UTC GitHub refused to start the test and screenshot runs with "recent account payments have failed or your spending limit needs to be increased". The owner needs to sort that out under Billing and plans in their GitHub settings. Then: test run, screenshot run, simulator app, merge.

What's in it:

- The Today walk card used the base step goal while the Plan screen used the plan's target, so the two suggested different walks for the same time. Both now ask `PlanStore.stepTarget(on:goal:)`.
- A single walk is capped at an hour. Walk windows now carry the steps they add and say so when one walk isn't enough, instead of claiming it covers the rest.
- The plan builder opens on a target above what the user already walks and won't start a flat plan. The sample plan ramps for the same reason.
- The day strip on Today runs to the screen edges, so the first day no longer looks clipped.
- The sleep card says "Asleep 11:00 PM to 6:01 AM", so it no longer seems to disagree with the stage chart, which can run on into time spent awake in bed.
- Week and month recap cards show the current streak.
- Trend comparisons for steps, water and strain leave out today's unfinished total.
- A short last row of badges is centred, and empty days in the streak grid show up on dark glass.
- Six new tests: three for walk windows, two for the planner, one for `PlanStore`.

## Polish pass (2026-12-08)

The owner said the rebuild was better but had "miles for improvement", and asked that sample data stop asking for Apple Health. What changed:

- Sample data loads straight away and skips every Apple Health prompt.
- Score rings are gradient arcs with a lit tip, and the numbers count up. Both respect Reduce Motion.
- Today has a two-week day strip for looking back, a timeline of the day, and an hourly step chart with a pace line.
- Score screens show heart rate coloured by zone, HRV and resting heart rate against their usual range, a bedtime chart, and workouts found from heart rate. See [[ADR-0005 Workouts, intensity and scores off the phone]].
- Onboarding, Trends (seven measures), Water (a liquid globe) and You (a stats header) were redone.
- A new Scores widget for the Home and Lock Screens, and restyled Steps and Water widgets. The Watch has pages for scores, steps and water, and a Recovery complication. Scores reach both from the phone, stamped with the day.
- Streak, Achievements and Recap were rebuilt, and the share card carries the scores.
- New app icon: one glowing ring in light, dark and tinted, plus the Watch. The source is in `tools/icon/`.

## Liquid Glass (2026-12-08)

Builds run on GitHub's `xcode-27` runner (macOS 27, Xcode 27.1, iOS 27 SDK), and the minimum is iOS 26 and watchOS 26.

- The tab bar, navigation bars and sheets are system glass. The tab bar shrinks on scroll, and on iOS 27 Coach sits apart as a prominent tab.
- Cards, buttons, chips, the streak pill and the coach input all use `glassEffect`, through `glassSurface` in `App/DesignSystem/Glass.swift`.
- Every screen has a soft tinted backdrop (`AmbientBackdrop`), so the glass has colour behind it to bend. It switches off with Reduce Transparency.
- The screenshot workflow skips two-screen iPhone simulators, because simctl can't choose a display for them.

## Rebuild (2026-12-08)

The owner found the first build generic and asked for Bevel's level.

- Today is a score dashboard: Sleep, Recovery and Strain rings, a plain-language read of the day, then steps, water, energy, vitals and the next walk. Each ring opens a detail screen with history and what went into the number. See [[ADR-0004 Scores and the AI coach]].
- AI coach tab using the owner's Claude API key (Keychain), with opt-in sharing of today's numbers.
- One look in light and dark instead of four themes. Four tabs instead of five.

## Found and fixed by visual QA

- Polish pass, three rounds: a badge with no symbol (SF Symbols number circles stop at 50), a streak list that ran on, labels cut off ("Resting heart r...", "Longest stre..."), Watch rings touching the edge of the 49 mm screen, axis labels like "N 25", and "8h 0m". The third round's fixes are the commit waiting for a build.
- Rebuild: the sleep stage timeline drew thin lines instead of blocks.
- Earlier: launch crash from main-actor callbacks, theme contrast, Insights axis (see git history and [[QA 2026-12-08]]).

## Not verified

- Commit `b9dbfbb`, until GitHub runs builds again.
- Anything on a real iPhone or Watch: HealthKit permissions, real step data, widgets on a Home Screen, Siri phrases, complications. Needs a device and an Apple Developer team.
- WeatherKit: needs the capability on a paid Apple Developer team. Without it the app falls back to sun times only, which is by design.
- Sleep, recovery and strain on real nights and workouts. The fixtures prove the screens work, not that the numbers match how someone feels.
- The coach against the live API. It needs the owner's key, and no request has been sent yet.
- Widgets and the Watch get new scores only after the iPhone app has been opened that morning.

## Next

1. Owner: fix GitHub billing so Actions can run. Then build, check and merge `feature/polish`.
2. Run on the owner's iPhone (needs Apple Developer membership, $99/year, owner's call).
3. Background refresh, so widgets and the Watch get the morning's scores without opening the app.
4. Product film: first cut done (`video/`, 60 s, 1080 × 1920). Refresh it after device testing.

## Decisions

- Mac route: GitHub Actions for builds, tests and screenshots. Revyl kept as an option for interactive testing (owner's choice, 2026-12-07).
- [[ADR-0001 XcodeGen and a domain package]]
- [[ADR-0002 Rule-based walking planner]]
- [[ADR-0003 Shared state for widgets, Siri and Watch]]
- [[ADR-0004 Scores and the AI coach]]
- [[ADR-0005 Workouts, intensity and scores off the phone]]
