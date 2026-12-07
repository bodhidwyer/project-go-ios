---
type: design
status: active
updated: 2026-12-07
tags: [design, tokens]
code: App/DesignSystem
---

# Design system

Code lives in `App/DesignSystem`. This note explains the choices; the Swift files are the source of truth for values.

## Principles

1. **One number leads.** Each screen has a single headline figure. Everything else is visibly secondary.
2. **Type before chrome.** Hierarchy comes from size and weight, not cards and shadows. No floating rounded rectangles around stats.
3. **Canvas and sheet.** A full-bleed colour canvas carries the hero; a sheet with 32pt top corners rises from the bottom and holds detail and actions. Screens vary what sits on the canvas (chart, bottle, plan) so they don't read as one template.
4. **Colour means something.** Activity, hydration and highlight each own one hue. Nothing is coloured for decoration.
5. **Missing data looks missing.** A dash, never an invented zero.

## Colour (semantic names)

| Token | Use |
|---|---|
| `canvas` | Full-bleed background behind the hero |
| `sheet` | Raised surface for detail and actions |
| `rule` | Hairlines and empty track segments |
| `primaryText` / `secondaryText` | Text on the sheet |
| `canvasText` / `canvasSecondaryText` | Text on the canvas (differs from sheet text in Signal) |
| `activity` | Steps, progress, primary buttons |
| `hydration` | Water |
| `highlight` | Streaks, the water percentage, moments worth noticing |
| `success` / `warning` | Status and validation |
| `onAccent` | Text and icons on accent fills |

### Themes

| Theme | Canvas | Activity | Character |
|---|---|---|---|
| Night (default) | #0B0B0F | volt #D4FF3A | Quiet, high contrast, OLED friendly |
| Paper | warm #F3F1EA | field green #1F7A3A | Daylight, editorial |
| Signal | ultramarine #2B2CF5 | lemon #F2FF5C | Loud colour field, white sheet |
| Focus | black | off-white | Monochrome, outlined chart bars, minimal colour |

Text on accent fills uses the theme's `onAccent`: near-black on Night, Signal and Focus (their accents are light), white on Paper (its green and blue are dark). Contrast still needs measuring on device before any theme is called finished.

## Typography

SF Pro throughout, no bundled fonts (no licensing questions). The voice comes from SF Pro's **expanded width** at heavy weight for numbers and titles.

| Role | Style |
|---|---|
| Hero number | 76pt heavy expanded, tabular digits, scaled with `@ScaledMetric` relative to Large Title |
| Metric | Title 2 bold expanded, tabular |
| Section title | Title 3 bold expanded |
| Label | Subheadline medium |
| Caption | Caption medium |
| Micro | Caption 2 semibold condensed (badges like "Health") |

Units sit beside numbers in Label size, baseline-aligned. Heroes allow `minimumScaleFactor(0.6)` so "48,210" fits on an SE at large text sizes rather than truncating.

## Spacing and shape

4pt grid. `xxs 4 · xs 8 · s 12 · m 16 · l 24 · xl 32 · xxl 48`, page margin 20. Radii: chip 10, control 16, sheet 32, all continuous corners. Touch targets at least 44pt.

## Progress

Steps and water use the **track bar**: a row of short capsules (24 for steps, 16 for water) that fill left to right, partial segments included. It reads like a running track, scales down to widgets, and avoids the generic big ring. Rings are reserved for Watch complications, where the system expects them.

## Charts

Swift Charts. Bars use a 4pt corner radius. Today/current period in the full accent; history at 45% opacity. Focus theme switches to outlined bars. Axes are minimal: hour labels every 6 hours, no y-axis on small charts. A chart must answer a question or it doesn't ship.

## Materials, borders, shadows

Materials only on transient overlays (the undo bar). No drop shadows on content. Borders only for selection state.

## Icons

SF Symbols only, one weight per context. No emoji anywhere in the UI.

## Haptics

| Event | Feedback |
|---|---|
| Water logged, value saved | medium impact |
| Selection change (chips, steppers, theme) | selection tick |
| Goal reached | success notification |
| Validation problem | warning notification |

All gated by the Haptic feedback setting.

## Accessibility

Dynamic Type on every text style. Heroes are combined accessibility elements that read "7,842 steps of 8,000". Track bars expose a percent value. Animations honour Reduce Motion. Each theme needs a contrast pass on device before it's called finished (see [[Known Issues]]).
