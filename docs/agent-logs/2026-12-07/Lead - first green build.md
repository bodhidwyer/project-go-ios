---
type: handoff
agent: lead
task: Get the first macOS build green
branch: main
date: 2026-12-07
---

# Handoff: first green build

**Repo.** Moved to `bodhidwyer/project-go-ios` (owner locked out of the old account).

**Runs.**
1. 47933147129: 55/55 ProjectGoKit tests passed; app failed on two Swift 6 sendability errors in `ReminderScheduler`.
2. 47934845889: sending `UNUserNotificationCenter` across isolation. Switched every notification call to callback APIs.
3. 47936272498: app built; 3 HydrationStore tests crashed because the tests dropped the `ModelContainer`.
4. 47937716736: nonisolated `tearDown` on a main-actor test case. Removed.
5. 47939388317 on `1d8a24a`: **green.** 55 kit tests + 8 app tests passed. Xcode 16.4, Swift 6.1.2, iPhone SE (3rd gen) simulator, iOS 18.5 SDK.

**Lesson.** Under Swift 6, UserNotifications' async APIs can't be used from the main actor; use the completion-handler versions. A `ModelContext` doesn't keep its container alive.

**Open.** Visual QA (needs Revyl), clone onto the owner's PC, next screens.
