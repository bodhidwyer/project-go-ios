---
type: testing
updated: 2026-12-08
---

# Known issues

1. **Nothing tested on a real device yet.** Simulator only. HealthKit permission sheets, real step data and Siri need an iPhone.
2. **Water from a widget or Siri reaches Apple Health late.** It waits in the app group until the app next opens (see [[ADR-0003 Shared state for widgets, Siri and Watch]]).
3. **Streak nudge needs the app opened that day** to know the goal is met. Without a launch it still fires.
4. **WeatherKit needs a paid developer team.** Without it, walk suggestions use sun times and walking hours only.
5. **Watch app has no icon yet.** The iPhone icon exists (`docs/design/icon/icon.html` is its source); the Watch target needs its own asset catalog.
6. **Watch screens not screenshotted yet.**

## Contrast (WCAG), measured 2026-12-08

| Pair | Ratio | Use |
|---|---|---|
| Night secondary text on canvas | 7.06 | body |
| Night dark label on volt | 16.99 | buttons |
| Paper secondary text on canvas | 4.74 | body |
| Paper white on green | 5.38 | buttons |
| Paper white on water blue (`#0870B8`) | 5.22 | buttons, was 3.97 |
| Signal white on blue canvas | 7.55 | hero |
| Signal 72% white on canvas | 4.63 | captions |
| Signal highlight `#FFA47E` on canvas | 3.91 | large numbers only, was 2.82 |
| Signal sheet highlight `#C2410C` on sheet | about 5 | streak history |
| Focus secondary text on black | 6.25 | body |
