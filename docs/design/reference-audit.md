---
type: research
status: active
created: 2026-12-07
verified: 2026-12-07
tags: [research, design, reference]
sources:
  - https://apps.apple.com/us/app/id6739782103
  - https://techradar.com/computing/websites-apps/go-club
---

# GO Club reference audit

What GO Club looks like and does, based on the public App Store listing (US storefront, six marketing screenshots, description and version history) and TechRadar's review. Each finding is tagged:

- **[seen]**: visible in a screenshot or stated on the listing.
- **[inferred]**: my reading of what I saw. Treat it as a guess.
- **[not seen]**: I couldn't find it. Design decisions there are ours.

Linked from [[Project Dashboard]]. Feeds [[design-system]] and [[feature-matrix]].

## Sources and their limits

| Source | What it gave | Limit |
|---|---|---|
| App Store listing | Description, free vs premium list, version history, iOS 17+ / watchOS 10+, 108 MB, Editors' Choice, 4.6 from ~2.3K ratings | Marketing copy |
| Six App Store screenshots | Steps, Water, Plan/Streaks, Watch, privacy panel | Marketing composites at 460px wide. Colours and sizes are approximate |
| TechRadar review | Water slider + Add flow, 2.5 L default goal, bottle graphic, stats under the step count | Written review, few specifics |
| Official website | Not found. Searches for the developer (Arkade Club Pvt. Ltd.) returned nothing useful | Website-only screens unaudited |

The developer is Arkade Club Private Limited. The app began as "Go Steps" (Feb 2025) and was renamed when hydration arrived in v1.0.3.

## 1. General visual identity

- [seen] Saturated, flat colour fields fill whole screens: an electric ultramarine blue is the signature, with a red-orange variant and a near-black variant in marketing.
- [seen] Huge lowercase marketing headlines in a heavy, rounded geometric sans ("step. sip. repeat.", "tiny habits. big impact."). Accent words switch to yellow or green.
- [seen] Giant, blurred, partly cropped numerals sit behind the phone in every screenshot. A texture device, not UI.
- [seen] Grain/noise texture on the coloured backgrounds.
- [inferred] The personality is sporty and a little loud in marketing, but calmer inside the app: one colour field, one big number, a white sheet.

## 2. Colour

- [seen] In-app canvas: vivid blue (roughly #2B2CF5 by eye; not sampled).
- [seen] Steps accent: coral/orange-red for the plan line chart, and for the 18% on the Water screen.
- [seen] Highlight: acid yellow (streak capsule, Watch progress bar).
- [seen] Sheet: off-white with near-black text.
- [seen] Watch and dark marketing panels: near-black with neon green, yellow, orange, blue.
- [inferred] The palette is built from a few high-saturation accents over one dominant field. Few greys.

## 3. Typography

- [seen] Very large tabular numerals in a heavy geometric grotesk ("3,627", "7,842", "18%", "350ml").
- [seen] Units set much smaller beside the number ("2.96km", "288kcal", "/ 9,000").
- [seen] Section titles are big and bold on the canvas ("Smart Walking Plan", "Streaks").
- [seen] Tiny labels under stats ("Steps • Today", "Daily goal", "Consumed").
- [inferred] It's likely a custom or licensed font, not SF Pro. We won't copy it. We get a similar wide, heavy feel from SF Pro's expanded width.

## 4. Information hierarchy

- [seen] One headline number per screen, always the largest thing.
- [seen] Supporting stats in a row of three with no card chrome (distance, calories, floors).
- [seen] A primary "+ Add" pill beside the headline number on the sheet.
- [inferred] Charts sit above the number on Steps, bottle beside the percent on Water. Visual first, number second, actions last.

## 5. Spacing and composition

- [seen] A coloured top region (chart or bottle) with a rounded white sheet rising from the bottom holding the number and actions.
- [seen] Generous outer margins; content is left-aligned.
- [inferred] Roughly a 20pt page margin and a large sheet radius (~30pt). Not measured.

## 6. Navigation

- [seen] Bottom bar with four icons: steps (shoe), water (drop), plan/list, settings (gear). Active item sits in a darker pill.
- [seen] D / W / M segmented control top-left on Steps; a chart icon top-right.
- [seen] v2.0.0 notes mention a "new tab bar and gradient".

## 7. Components

- [seen] Pill buttons ("+ Add", "View >").
- [seen] Small stat chips with an icon ("8,500 Daily goal", "55% Completed").
- [seen] Streak visual: a thick yellow rounded "track" shape beside "4,065 steps to keep streak".
- [seen] Day counters "0d" / "28d" for current vs best streak.
- [seen] Watch: horizontal segmented bar from 0 to 10K, circular gauges for steps and water.

## 8. Data visualisation

- [seen] Steps: vertical rounded bars, today's bar highlighted in white, the rest translucent.
- [seen] Plan: a stepped cumulative line through the day against a light grid.
- [seen] Annual panel: dense thin vertical lines (a "barcode" of days) with total steps and a large completion percent.
- [seen] Comparison bars: "you're walking less this year compared to last year" with two horizontal bars.

## 9. Motion

- [not seen] Screenshots are static. Release notes and the review don't describe motion. Our [[motion-system]] is our own work.

## 10. Widgets

- [seen] Listing mentions Home Screen and Lock Screen widgets, a "Steps + Sips" combined widget (v1.4.0), redesigned widgets (v1.3.2).
- [not seen] Widget visuals themselves weren't in the screenshots I could load.

## 11. Apple Watch

- [seen] App plus complications: a wide rectangular complication with steps, distance and a yellow segmented bar; circular complications for steps (orange ring) and water (blue ring with "1,500 ml").
- [seen] Shortlisted as a 2025 App Store Award finalist for Apple Watch App of the Year.

## 12. Feature notes from the version history

Siri for steps and water (1.4.x), Golden Hour indicator, Weekly and "Away" summaries, 14 languages, Dynamic Type (1.3.x), selectable bottles including a branded tumbler, shareable walking stats, iOS 26 Liquid Glass redesign, Apple Intelligence onboarding, CarPlay and Vision Pro widgets (1.1 to 1.2), new icons and iMessage stickers (2.0.1).

Premium-only on GO Club, free for everyone in ours: advanced stats, extra widgets and customisation, unlimited history, themes, enhanced goals, AI smart walking plans, Golden Hour slots.

## 13. Why it feels refined

- [inferred] Restraint. One colour field, one number, one action per screen.
- [inferred] Type does the work that cards and shadows do in weaker apps.
- [inferred] Every number has its unit set small and close, so values scan quickly.
- [seen] Reviews mention layout trouble on small screens (iPhone SE). We should test SE-size layouts from day one.

## What we take, and what we don't

We take the structure: a colour canvas, a rising sheet, one hero number, small units, stat rows without card chrome. We don't take their font, the exact blue as our only identity, the shoe icon, bottle artwork, marketing headlines or any copy. Our default theme is a dark "Night" canvas with a volt-green accent. The saturated blue lives on as one of four themes ("Signal") because a colour-field theme suits this kind of app, not to pass as theirs.
