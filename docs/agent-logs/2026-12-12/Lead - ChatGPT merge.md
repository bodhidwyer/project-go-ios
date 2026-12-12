---
type: handoff
date: 2026-12-12
tags: [handoff, stride, merge, build]
---

# Merging ChatGPT's changes into Stride

**Why:** between 2026-12-10 and 2026-12-11 the owner had ChatGPT work on the Windows checkout (`C:\Users\BD\GO REMAKE\project-go-ios`). Nothing was committed, so GitHub didn't have it, and the Geist font work had moved on in the meantime. The owner asked for the changes to be adopted, not reverted, and for the work to carry on.

**What ChatGPT changed** (58 files, about 3,800 lines added; its own notes are in [[PROJECT_STATUS]] under "Feature expansion" and in `docs/product/feature-expansion.md`):

- Coach: the Claude API client and the Keychain key store are gone. The coach uses Apple's on-device Foundation Models when the phone has them ready, and topic-based tips otherwise. First launch deletes the old Anthropic key. Conversation history is opt-in and local.
- Insights: correlation explorer, progress calendar with notes, weekly AI recap, weekly habit experiment, year over year.
- Settings: dashboard order and saved layouts, hydration goal suggestion, local backup and restore (JSON file the owner shares), sleep wind-down reminder, wearables guide, goals per weekday and recovery days.
- Reminders: quiet hours, snooze, custom text, sound switch, pausing water reminders during calendar events (EventKit, event times only).
- Report export (CSV and PDF), water timing, recovery weeks in walking plans, streak grace token, two more Shortcuts.
- Widgets: more metrics, colour packs, a Lock Screen quick-add. Watch: a walk timer page with intervals, and more water complication sizes.
- Privacy: the privacy manifest declares no collected data, Stride's own files and the App Group container are kept out of device backups, and `PRIVACY.md` plus an App Store submission pack were added.

**What was done here:**

- The Remote Control session on the PC committed the changes through a temporary index (the folder itself is untouched) as `e37688f`. The PC's permission check blocked its push, so the owner pushed `chatgpt/snapshot-2026-12-12` by hand. A secrets scan of the changed files found nothing.
- `9706692` merged it onto `99964a6` (Geist). Conflict choices are listed in [[PROJECT_STATUS]].
- `a2cf7d6` and `0a6b892` fixed what only the Mac build could see: the complications target was missing `VolumeFormat.swift`, and the Watch walk timer formatted an `Int` as a time. Also: a dash instead of 0 for unknown water on the complication, no made-up 0 steps on the Today focus card, and a cap of 48 one-off calendar-aware water reminders.
- Run [48929725899](https://github.com/bodhidwyer/project-go-ios/actions/runs/48929725899) on `0a6b892`: 90 kit and 46 app tests passed (iPhone Duo, iOS 27.2, Xcode 27.1), Watch built, no warnings, xtool built the app and both extensions.
- WSL: `~/ProjectGo` is a git clone of the repo on `feature/stride-pro`, and `~/run.sh` links to its `run.sh`. The old copy is `~/ProjectGo.before-git-2026-12-12`.

**Split with the other thread:** the App Store thread owns the Stride Plus paywall (`Features/Plus`, monthly, yearly and lifetime, the old supporter purchase still unlocks), the Plus gating, the remaining feature rows, the redesign and the website (`feature/stride-web`). This thread did the merge, the build fixes and the WSL clone.

**Worth a decision later** (left as ChatGPT made them):

- Backups: Stride's JSON files and the whole App Group container are excluded from iCloud and device backups. That keeps water logs and the coach history off backups, but a new iPhone also starts without settings, walking plans or the streak grace token unless the owner made a local backup first.
- Weekday goals and recovery days apply to past days too, so changing them can change an old streak.
- Calendar pausing asks for full calendar access, which App Review may question for a water reminder.

**Next:** install on the phone with `~/run.sh` and look at ChatGPT's screens, run `screenshots.yml` for the new Insights and Settings pages, and run CI again on whatever is the newest commit on `feature/stride-pro`.
