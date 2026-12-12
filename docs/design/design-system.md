---
type: design
status: active
updated: 2026-12-08
tags: [design, tokens]
code: Sources/ProjectGo/DesignSystem
---

# Design system

Code lives in `Sources/ProjectGo/DesignSystem` and `Sources/ProjectGo/Components`. This note explains the choices. The Swift files hold the actual values.

This replaces the first design (four themes, expanded type, segmented track bars). That look was dropped in the rebuild, see [[ADR-0004 Scores and the AI coach]].

## Principles

1. **Scores lead.** Today opens on three rings: sleep, recovery and strain. Everything else is a card below them.
2. **Colour means a metric.** Each metric owns one hue and nothing else is coloured. A glance at a card tells you what it measures.
3. **Glass on colour.** Cards and controls are Liquid Glass (`glassSurface`). Every screen has a soft tinted backdrop behind them (`AmbientBackdrop`), because glass on flat black just looks grey.
4. **Calm motion.** Rings fill with a spring and numbers count up with them. All of it stops under Reduce Motion, and the backdrop goes flat under Reduce Transparency.
5. **Missing data looks missing.** A dash, never an invented zero.

## Colour

One look, in light and dark. "Automatic" follows the system.

| Token | Dark | Light | Use |
|---|---|---|---|
| `recovery` | #41E0A6 | #0B8A5E | Recovery, success |
| `strain` | #FF8A50 | #C4501A | Strain, streaks (`highlight`) |
| `sleep` | #A597FF | #5A46D6 | Sleep |
| `activity` | #F5CD4B | #B07C00 | Steps (graphics only, so the light version is held to 3:1) |
| `hydration` | #58B7FF | #0A6CB8 | Water |
| `canvas` / `card` | black / #131316 | #F2F2F5 / white | Page and card fallbacks when glass is off |

Sleep stages (`sleepDeep`, `sleepCore`, `sleepREM`, `sleepAwake`) go from dark to light, so a night reads like a depth chart even without labels. Heart rate zones 1 to 5 (`zones`) run from cool blue to hot red.

## Type

Stride is set in Geist (Vercel, SIL Open Font License) in four weights: Regular, Medium, SemiBold and Bold. The files and the licence sit in `Resources/Fonts`. `Font.app(_:weight:)` in `DesignSystem/Tokens.swift` ties every size to a Dynamic Type text style through `relativeTo:`, and the system font stands in if the files are missing. Extensions and the Watch app register the files themselves through `StrideFonts`. SF Symbols keep the system font so their weights line up. Scores and counts use tabular digits.

ChatGPT's pass on 2026-12-10 had switched the type to Avenir Next. The Geist change landed on GitHub at the same time and won the merge on 2026-12-12, because the owner had asked for a new font in that thread.

| Role | Style |
|---|---|
| Giant number (today's steps) | Geist Bold, 64pt scaled from the large title |
| Hero number (score detail) | Geist SemiBold, scaled from the ring size |
| Ring value | Geist SemiBold, about a quarter of the ring |
| Metric | Title 2 Geist SemiBold, tabular digits |
| Card title | Subheadline Geist SemiBold |
| Label / caption / micro | Subheadline Regular, caption Medium, caption 2 SemiBold |

## Shapes and spacing

4pt grid: `xxs 4 · xs 8 · s 12 · m 16 · l 24 · xl 32 · xxl 48`, page margin 20 (cards use 16). Radii: chip 10, control 14, card 22, sheet 32, all continuous. Touch targets at least 44pt.

## Components

- `ScoreRing`: a track tinted with the metric colour, a gradient arc that deepens towards a glowing tip, and a counting number. Widgets pass `animated: false`.
- `ProgressCapsule`: thin gradient bar where a ring would be too much.
- `Card` and `CardTitle`: the glass card and its symbol-and-title header.
- `PrimaryButtonStyle` and `ChipButtonStyle`: glass capsules. The main call to action uses `buttonFill` (white on dark, black on light), not a metric colour.
- Medals (Achievements): earned ones glow in their category colour, locked ones are a dashed outline with a faded symbol and a small lock.

## Charts

Swift Charts throughout. Days that miss a goal are a neutral grey rather than a faded tint, because a faded gold looks muddy. Goals are dashed rules. Axes say "Nov 25", not "N 25". The heart rate chart colours its line by zone over faint zone bands.

## Widgets and Watch

Widgets follow the Home Screen's appearance, not the app's setting, and use the card colour with a glow of their metric in one corner. Rings and bars are marked accentable for the tinted and clear Home Screen styles. Score values on the Lock Screen are marked privacy sensitive.

The Watch is always dark. Each page has its metric colour as a glow from the top.

## App icon

One score ring whose colour runs from sleep lavender through recovery mint and steps gold to strain ember, with a lit tip. Light, dark and tinted versions plus a Watch icon. `tools/icon/make_icon.py` draws it, and `tools/icon/render.js` renders the PNGs. The first icon's sources are kept in `docs/design/icon`.

## Icons

SF Symbols only. No emoji anywhere in the UI.
