---
type: design
status: active
updated: 2026-12-07
tags: [design, motion]
code: App/DesignSystem/Tokens.swift
---

# Motion system

Motion confirms that something happened. If an animation doesn't explain a change or acknowledge a touch, it goes.

## Curves

| Name | Definition | Used for |
|---|---|---|
| `settle` | spring, response 0.55, damping 0.86 | Data arriving: track bars filling, water level, undo bar in/out |
| `press` | spring, response 0.25, damping 0.7 | Button and chip press scale (0.97 / 0.94) |
| `swap` | ease in-out 0.28s | Content replaced in place: onboarding pages, chart range changes |

No bounce beyond a slight settle. No looping motion except the water surface.

## Specific behaviours

- **Numbers** use `.contentTransition(.numericText(value:))`, so digits roll in the direction of change. They animate only when the value changes, not on every view refresh.
- **Track bar** animates its fill fraction with `settle`. Segments fill in order, partial segments included.
- **Water level** animates from old to new level with `settle`. The surface ripples with a slow sine wave (about one cycle every 3 seconds, 5pt amplitude) driven by `TimelineView` at up to 30 fps.
- **Undo bar** slides up from the bottom edge with a fade, stays 5 seconds, slides back.
- **Goal reached** gets a success haptic, no confetti.
- **Charts** (planned): bars grow from the baseline on first appearance only; range switches cross-fade with `swap`.

## Reduce Motion

`Motion.resolve(_:_:)` returns `nil` when Reduce Motion is on, so changes snap. The bottle's wave stops and its surface goes flat. Press scaling is disabled. Numeric content transitions remain (the system already tones these down).
