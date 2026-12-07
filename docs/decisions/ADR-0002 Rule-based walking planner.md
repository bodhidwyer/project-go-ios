---
type: decision
status: accepted
date: 2026-12-07
tags: [product, plans]
---

# ADR-0002: Rule-based walking planner

**Context.** GO Club sells "AI Smart Walking Plans". The spec forbids calling something AI just because it produces text, forbids paid APIs and API keys, and asks us to check Apple's on-device models.

**Options.** (1) External LLM API: ruled out by the spec. (2) Apple's on-device Foundation Models framework: needs iOS 26 and Apple Intelligence hardware, which our iOS 17 deployment target can't assume. (3) A transparent rule-based planner.

**Decision.** `WalkingPlanner` in ProjectGoKit. Baseline is the median of the last 14 recorded days (or self-reported with under 5 days of data). Targets rise at most 10% a week (minimum 500 steps), capped by the minutes the user says they have at their chosen pace. If the goal isn't safely reachable in time, the plan says so and shows what is.

**UI wording.** "Smart walking plan" or "Adaptive plan". Never "AI".

**Later.** On iOS 26+ devices with Apple Intelligence, on-device models could write the plan's explanatory text from the planner's numbers. The numbers stay deterministic.
