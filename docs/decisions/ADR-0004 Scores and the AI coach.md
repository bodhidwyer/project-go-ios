---
type: decision
status: accepted
date: 2026-12-08
tags: [decision, scores, coach, privacy]
---

# ADR-0004: Sleep, recovery and strain scores, and the AI coach

## Context

The owner tested the first build and found it generic. They pointed at Bevel as the bar: three daily scores up top, calm cards, and a coach. The owner later asked for an AI coach that costs them nothing and asks no user to provide a key.

We copy Bevel's structure and feature set, not its assets. Its name, icons, artwork, colours and pixel-exact screens stay out of the app.

## Decision

**Scores live in ProjectGoKit** (`Scores/`), with tests, and use only Foundation:

- Sleep (0 to 100). Half the score is time asleep against the person's sleep need (default 8 h, set in You). The rest is 20% efficiency, 20% deep plus REM share (40% scores full marks) and 10% bedtime consistency against the median of the last seven nights. A part with no data drops out and the remaining weights are rescaled. Overlapping sources are flattened, and the most specific stage wins.
- Recovery (1 to 99). This morning's HRV (log scale) and resting heart rate are compared as z-scores against the person's own last 30 days. HRV weighs 0.6 and resting heart rate 0.25, and last night's sleep score adds 0.15. A logistic curve maps the result, so a normal morning lands in the low 60s. The score needs five baseline days and says "Learning" until then.
- Strain (0 to 100). Banister TRIMP over one-minute heart rate averages. Minutes below 30% of heart rate reserve count for nothing, and gaps between readings are capped at 10 minutes. The scaling is `100 × (1 − e^(−TRIMP/120))`. Maximum heart rate uses Tanaka's formula (208 − 0.7 × age), with age taken from Health or the birth year in You. A higher measured peak replaces the estimate, and the app says so when it has to fall back to 190 bpm.
- `DailyBrief` turns the scores into the read at the top of Today, along with a strain target for the day's recovery.

**The coach** uses Apple's Foundation Models framework on device when Apple Intelligence is available. It has no API key, server account, network request or per-question charge. On phones where the model is unavailable or still downloading, local topic-based tips remain available.

- A short health summary is included only when "Use today's numbers" is on. It stays on the device and is passed to the local model.
- The conversation and model session live in memory only. Starting a new conversation clears both.
- The coach does not diagnose or prescribe; score-based prompts remind the person to consider how they feel and contact a professional for concerning symptoms.

**Look**: one neutral design in light and dark (Automatic follows the system). Colour is reserved for data: recovery mint, strain ember, sleep lavender, steps gold, water blue. Tabs are Today, Trends, Coach and You, and Water and Plan open from cards on Today. Old saved themes map to the new ones (`night` to dark, `paper` to light, anything else to automatic).

## Consequences

- Sleep, recovery and strain need an Apple Watch. Without one, Today says so and shows steps and water as before.
- Preferences decode every key as optional now, so adding a setting no longer resets saved ones.
- The scores haven't been checked against real nights yet. That needs a device.
- Foundation Models needs a supported device, Apple Intelligence enabled and the model assets ready. The fallback works without those conditions.
