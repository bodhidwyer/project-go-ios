---
type: engineering
status: active
updated: 2026-12-07
sources:
  - https://docs.revyl.com/computers.md
---

# Remote Mac setup

The iOS Simulator only runs on macOS. We use two routes (owner's decision, 2026-12-07).

## 1. GitHub Actions (now)

`.github/workflows/ios.yml` runs on a `macos-15` runner: `swift test` for ProjectGoKit, then `xcodegen generate` and `xcodebuild test` on the newest available iPhone simulator, unsigned. Trigger it from the repo's Actions tab or:

```bash
gh workflow run ios.yml --ref <branch>
gh run watch
```

Cost: macOS minutes count 10x against the free allowance on private repos (a 2,000-minute plan gives roughly 200 macOS minutes). The workflow is manual-only until the owner opts into automatic runs.

Limits: build and tests only. No interactive simulator, so no screenshot-driven design review here.

## 2. Revyl computers (later, for visual QA)

Per Revyl's docs (read 2026-12-07):

- macOS computers need the Pro plan, which has no monthly fee.
- An owner adds a card in Settings > Billing & Usage (or `revyl billing add-card`). Adding a card charges a **$5 credit**.
- 1,200 free device minutes a month cover computer sessions. After that, sessions bill at the rate on revyl.com/pricing.
- Persistent computers also bill $0.04 per GB-month for disks and snapshots.
- Start one with `revyl computer create --os macos --wait --json` or from the dashboard.

Nothing gets started until the owner adds the card themselves and says go. Every session gets logged in [[Remote Mac Usage]] with start, stop and purpose. Sessions are stopped when idle.

## Physical-device checklist (simulator can't prove these)

- HealthKit permission sheet and real step data
- Background delivery and widget refresh timing
- Apple Watch pairing and WatchConnectivity
- Notification delivery at scheduled times
- Haptics
