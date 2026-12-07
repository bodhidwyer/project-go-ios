---
type: testing
updated: 2026-12-07
---

# Known issues

1. **No visual QA yet.** The app builds and tests pass, but no screen has been looked at on a simulator.
2. **Streak reminder always fires** at its hour, even if today's goal is already met. Fix: reschedule it from tomorrow when the goal is reached, or move it to a background refresh check.
3. **Theme contrast not measured.** Values were picked by eye; each theme needs a contrast pass.
4. **App icon missing.** The asset catalog has an empty slot; Xcode will warn.
5. **Paper theme + track bar** use the green on a light canvas; check legibility of partial segments on device.
