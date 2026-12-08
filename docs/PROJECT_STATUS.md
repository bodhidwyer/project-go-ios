---
type: status
updated: 2026-12-08
tags: [status]
---

# Project status

**Milestones:** 0 to 3 done. Milestone 4, the rebuild in Bevel's style (scores, new look, coach), is done on simulator, and the polish pass on top of it is merged. Remaining: the polish fixes and the motion pass, both waiting for a build, then real-device testing, App Store prep and a film refresh.

## Latest verified build

Commit `931784a`, merged to `main` on 2026-12-08.

- Test run [48031285135](https://github.com/bodhidwyer/project-go-ios/actions/runs/48031285135) on the `xcode-27` runner (macOS 27, Xcode 27.1, Swift 6.4): 85 of 85 kit tests and 31 of 31 app tests passed, and the Watch app built.
- Screenshot run [48031289436](https://github.com/bodhidwyer/project-go-ios/actions/runs/48031289436): iPhone 18 Pro simulator on iOS 27.2 and Apple Watch Ultra 4 (49 mm), Debug build with fixture data. Reviewed in [[QA polish 2026-12-08]].
- Simulator app [48031293998](https://github.com/bodhidwyer/project-go-ios/actions/runs/48031293998), pushed to the `sim-build` branch.

## Waiting for a build

Two branches haven't compiled. `feature/motion` (commit `dd67381`, draft [PR 1](https://github.com/bodhidwyer/project-go-ios/pull/1)) is the motion pass, built on top of `feature/polish` (`b9dbfbb`), so building `feature/motion` covers both.

On 2026-12-08 at 10:00 UTC GitHub refused to start the test and screenshot runs with "recent account payments have failed or your spending limit needs to be increased". Later runs (16:18, 16:35 and 20:16 UTC) were accepted but cancelled after 15 minutes with "The job was not acquired by Runner of type hosted". The owner needs to sort out billing or the spending limit under Billing and plans in their GitHub settings. Then: `ios.yml`, `motion.yml` and `screenshots.yml` on `feature/motion`, review the clips and shots, `sim-build.yml`, fast-forward `main`.

What's in the polish fixes (`b9dbfbb`):

- The Today walk card used the base step goal while the Plan screen used the plan's target, so the two suggested different walks for the same time. Both now ask `PlanStore.stepTarget(on:goal:)`.
- A single walk is capped at an hour. Walk windows now carry the steps they add and say so when one walk isn't enough, instead of claiming it covers the rest.
- The plan builder opens on a target above what the user already walks and won't start a flat plan. The sample plan ramps for the same reason.
- The day strip on Today runs to the screen edges, so the first day no longer looks clipped.
- The sleep card says "Asleep 11:00 PM to 6:01 AM", so it no longer seems to disagree with the stage chart, which can run on into time spent awake in bed.
- Week and month recap cards show the current streak.
- Trend comparisons for steps, water and strain leave out today's unfinished total.
- A short last row of badges is centred, and empty days in the streak grid show up on dark glass.
- Six new tests: three for walk windows, two for the planner, one for `PlanStore`.

## Motion pass (2026-12-08)

The owner asked to "improve animation a bunch". Unbuilt, see above. Details in [[motion-system]].

- Screens arrive in reading order, and Today's three rings fill one after another.
- Today's rings, water card, walk card and streak pill zoom into their screens and shrink back on the way out.
- Selection pills glide between days, water servings and Trends measures.
- Lines draw on and bars grow on every chart. Trends slides between periods.
- The water globe runs on one clock: a falling drop, a ripple, a springy rise and a slosh that settles.
- Goals reached get a checkmark pop, a pulse and the success haptic.
- Streak count and grid, medal shine and turn, coach bubbles and typing dots, onboarding rings.
- Everything respects Reduce Motion. Debug builds take `-PGDemo` scripts, and `motion.yml` films them to the `qa-motion` branch.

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

- Commits `b9dbfbb` and `dd67381` (the motion pass), until GitHub runs builds again. The motion pass also needs its clips watched.
- The zoom transitions on iOS 26.0 to 26.2, where an interactive swipe back can leave the source card blank (Apple FB21078443).
- Anything on a real iPhone or Watch: HealthKit permissions, real step data, widgets on a Home Screen, Siri phrases, complications. Needs a device and an Apple Developer team.
- WeatherKit: needs the capability on a paid Apple Developer team. Without it the app falls back to sun times only, which is by design.
- Sleep, recovery and strain on real nights and workouts. The fixtures prove the screens work, not that the numbers match how someone feels.
- The coach against the live API. It needs the owner's key, and no request has been sent yet.
- Widgets and the Watch get new scores only after the iPhone app has been opened that morning.

## Next

1. Owner: fix GitHub billing so Actions can run. Then build `feature/motion` (it includes the polish fixes), film it, check the clips and screenshots, and merge.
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
