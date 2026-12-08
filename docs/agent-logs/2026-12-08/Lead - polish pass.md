---
type: handoff
date: 2026-12-08
tags: [handoff]
---

# Polish pass

**Why:** the owner tried the rebuild and said it was better, with "miles for improvement". They asked for sample data that doesn't ask for Apple Health, and for everything else to improve.

**What was done** (branch `feature/polish`; `931784a` merged to `main`):

- Sample mode skips every Health prompt and loads at once.
- New ring drawing, Today's day strip, timeline and pace chart, richer score screens, workouts found from heart rate, and redone onboarding, Trends, Water, You, Streak, Achievements and Recap.
- Scores widget, restyled Steps and Water widgets, Watch pages and a Recovery complication. Scores reach them stamped with the day ([[ADR-0005 Workouts, intensity and scores off the phone]]).
- New app icon, drawn by `tools/icon/make_icon.py` and `render.js`.
- Tests: 85 kit and 31 app tests pass on `931784a`.
- Three screenshot reviews; see [[QA polish 2026-12-08]].

**Open:**
- `b9dbfbb` (third review's fixes plus six tests) is on `feature/polish` but hasn't compiled. GitHub won't start Actions jobs until the owner fixes billing ("recent account payments have failed or your spending limit needs to be increased"). After that: run `ios.yml`, `screenshots.yml` and `sim-build.yml` on the branch, check the shots, then fast-forward `main`.
- Real-device testing and the first live coach request still need the owner.

**Watch out:**
- Screenshot arguments: `-PGTab` takes any deep link (`sleep`, `recovery`, `strain`, `coach`...), `-PGScreen onboarding` with `-PGPage 0...2`, `-PGScroll bottom` for the lower half of long screens. The Watch takes `-PGPage scores|steps|water`.
- The Water screen ignores `-PGScroll bottom`, probably because its list loads after the first layout.
- Fixture data never reaches widgets or the Watch: `WidgetBridge.publish` returns early in sample mode.
- Step targets: from `b9dbfbb` on, ask `PlanStore.stepTarget(on:goal:)`. Don't read the plan or the goal on your own, or Today and Plan drift apart again.
