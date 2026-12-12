---
type: handoff
date: 2026-12-12
tags: [handoff, stride, website]
---

# Stride website

**Why:** the owner asked for a web page for Stride, with landing-page references (dark, technical, bracketed headline words, annotated product shots). The App Store also needs a privacy policy URL and a support URL.

**What's in `web/`:**

- `index.html`: hero with the Today screen and callouts, a stats ticker, the three scores with their real weights, a recovery demo, a rail of ten screens, the on-device coach, widgets and Watch, privacy, Free vs Pro, FAQ and a beta call to action.
- `privacy/` and `support/`: written from `Info.plist` usage strings, `PrivacyInfo.xcprivacy` and the app code. Contact goes through GitHub issues because there's no support email yet.
- The recovery demo is `RecoveryScore.swift` ported to JS (`recovery()` in `site.js`). It assumes a log-HRV spread of 0.12 and a resting HR spread of 2.5 bpm where the app uses the person's own 30 days. The verdict bands and strain targets come from `TodayCopy.swift` and `DailyBrief.swift`.
- The Pro list, plan names and AI description match what the app thread sent on 2026-12-09 for `feature/stride-pro`: Apple Foundation Models on device, optional own Claude key, no prices printed.

**Checked:** headless Chromium at 1440x900 and an iPhone 15 Pro profile. No console errors, no CSP violations, nothing wider than the screen, sub-pages load. Every number on the page traces to a fixture screenshot or the scoring code.

**Not done:** Pages isn't switched on (owner's setting). The App Store and TestFlight links are placeholders until those exist. Not tested in Safari on a real iPhone.
