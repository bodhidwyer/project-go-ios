---
type: status
updated: 2026-12-14
tags: [status]
---

# Project status

**Milestones:** Stride Plus is finished on `feature/stride-pro` ([PR 7](https://github.com/bodhidwyer/project-go-ios/pull/7)): a monthly, yearly and lifetime paywall, Apple Intelligence write-ups, the This week widget, route and pace history, private challenges and heart-rate zone walks on Apple Watch. All 25 Plus features from [[feature-expansion]] are built. See the section below and [[Lead - Stride Plus]]. Before that, ChatGPT's expansion was merged with the Geist font ([[Lead - ChatGPT merge]]).

## Launch readiness (2026-12-14, PR 17)

The owner asked for a study of the top fitness apps on both stores, a comparison with Stride, the missing pieces built, and everything ready for TestFlight and App Store review. Comparison: `docs/product/Competitor comparison 2026-12.md`. Growth plan: `docs/product/Growth plan.md`. Submission pack: [[App Store submission pack]]. Handoff: [[Lead - Launch readiness]].

- **Built:** a walk recorder on the iPhone (Health workout with GPS route, splits, spoken split times, Live Activity, recovery after a crash), a review prompt that waits for good moments, a sidebar on the iPhone Duo's inner display, Control Center buttons for water and Record walk, backups turned back on, privacy manifests for every extension, and the push background mode removed because nothing uses it.
- **Tooling:** `screenshots.yml` has an `appstore` set that frames captures with captions (`tools/appstore/frame_screenshots.py`). `ios.yml` can export a signed `.ipa` without uploading (`testflight_export_only`), and build numbers are `yymmddHHMM`.
- **Built on `afa8b6c`:** run [49219142813](https://github.com/bodhidwyer/project-go-ios/actions/runs/49219142813), 125 of 125 kit tests and 46 of 46 app tests on the iPhone Duo simulator (Xcode 27.1), Watch built, no Swift warnings; the `package` job built with 0 warnings and wrote an unsigned App Store `.ipa`. The first run on `7020310` failed on a Swift 6 data-race error in the Live Activity hand-off, fixed in `afa8b6c`.
- Not done: nothing from this pass has run on a phone yet. Nothing has been uploaded. Waiting on the owner: privacy page live (website PR 5 and Pages), App Store Connect app, agreements and Plus products, App Group on all three App IDs, the four TestFlight secrets, EU trader status.

## Background refresh (2026-12-12)

Widgets and the Watch now get the morning's scores without the app being opened. The iPhone refreshes in the background about hourly in the day, first thing in the morning after a late night, and whenever Apple Health saves new sleep. The Watch picks up the iPhone's latest scores in its own background refresh. It only runs with the phone unlocked and needs a real device to see. Decision: [[ADR-0007 Background refresh]]. Handoff: [[Lead - Background refresh]].

## App Store .ipa from Linux (2026-12-12)

The owner wants `~/run.sh --ipa` to make an `.ipa` that `xtool upload` and App Store Connect accept. `tools/xtool/appstore_ipa.py` adds what Xcode would: the compiled icon catalog (compiled on GitHub's Mac, kept in `Resources/AppStore/`), the Xcode keys from the real SDK, App Store profiles and a distribution signature through rcodesign. Extensions without their own App Store profile are left out. On the owner's PC the signed `.ipa` (build `2612121509`) passed `rcodesign verify` and `xtool upload --check`; it hasn't been uploaded. Handoff: [[Lead - App Store ipa from Linux]].

## Phone install through Windows (2026-12-12)

The owner asked for the install to be done for them. `a55802b` is on their iPhone with both extensions. Two problems stood in the way: the usbipd link dropped halfway through every copy, and iOS refused an app asking for NFC and WeatherKit, which xtool's `XTL-` App ID doesn't have. `run.sh` now installs through Apple's phone service on Windows (WSL mirrored networking, Apple Devices open). Phone builds sign with `Stride.sideload.entitlements`, which leaves out those two. `--usbip` and `--all-capabilities` bring back the old behaviour. Handoff: [[Lead - Phone install through Windows]].

- **Built on `c73cc5e`:** run [48983344739](https://github.com/bodhidwyer/project-go-ios/actions/runs/48983344739), 109 of 109 kit tests and 46 of 46 app tests, Watch built, no Swift warnings (only the known `UIDeviceFamily` note). The `package` job passed shellcheck and the package check, and xtool 1.24.0 wrote `Stride.app` with both extensions and a 15.6 MB ipa. [PR 11](https://github.com/bodhidwyer/project-go-ios/pull/11) merged by fast-forwarding `feature/stride-pro`. The new `run.sh` hasn't run on the PC yet: the PC went offline before it landed.

## Stride Plus (2026-12-12, `feature/stride-pro`, PR 7)

The owner asked for a better font, a free AI for the whole app, 50 more features with 25 behind a paywall, more animation, widgets and Watch work. ChatGPT built most of the 60 features on the PC; this pass finished the rest and put Plus on sale. The owner picked monthly, yearly and lifetime on 2026-12-12. Handoff: [[Lead - Stride Plus]].

- **Paywall** (`9562182`): one sheet for every Plus feature, with the yearly plan marked Most popular, a free trial when the product has one, a lifetime card, the full feature list, Restore, Terms and Privacy. `PlusAccess` decides who has Plus; the old supporter purchase still counts. Debug builds have a switch to unlock Plus, because xtool builds can't buy anything.
- **Apple Intelligence** (`6562d74`): `OnDeviceAI` streams text from Apple's on-device model into the Today read, Coach replies, "Explain my score" on score pages and the weekly recap. Each has a plain fallback. The Today read only uses Health data when the coach summary switch is on.
- **This week widget, goal bursts, giant step count** (`d7ea6b5`): a medium and large Plus widget with seven days of steps; particle bursts when the step or water goal is met (off with Reduce Motion).
- **Route and pace history** (`f46e919`): walks and hikes recorded by Apple Watch or Fitness, read from Health, with the route on a map and pace over time.
- **Private challenges** (`aa14fc8`): step challenges shared as `stride://challenge` links. No server; each link carries a capped, checked payload. 10 tests.
- **Heart-rate zone walks** (`713f64a`): a walking workout on the Watch with live heart rate and taps when you drift out of the zone; the iPhone sends resting and maximum heart rate so zones match the strain score. Saves to Health as a workout with step collection off. 9 tests. Not yet run on a real Watch.
- **Branches:** the owner's WSL clone tracks `feature/stride-pro`, so only green work goes there. New work lands on `feature/stride-pro-next` first and `feature/stride-pro` fast-forwards to it once CI passes (PR 8 merged that way; PR 9 is the zone walks).
- **Built on `75a4383`:** run [48930569332](https://github.com/bodhidwyer/project-go-ios/actions/runs/48930569332), 90 of 90 kit tests and 46 of 46 app tests on the iPhone Duo simulator (iOS 27.2, Xcode 27.1), Watch built, no compiler warnings; xtool 1.24.0 wrote `Stride.app` with both extensions and a 15 MB ipa.
- **Built on `aa14fc8`:** run [48930571039](https://github.com/bodhidwyer/project-go-ios/actions/runs/48930571039), 100 of 100 kit tests and 46 of 46 app tests on the same simulator, Watch built, no compiler warnings. Xcode printed two project warnings: `UIDeviceFamily` in `Info.plist` (xtool needs it, so it stays) and the Health widget's version `1.0` against the app's `1.0.0` (fixed in `713f64a`).
- **Built on `713f64a`:** run [48956389665](https://github.com/bodhidwyer/project-go-ios/actions/runs/48956389665), 109 of 109 kit tests (the 9 new `HeartRateZoneTests` included) and 46 of 46 app tests on the iPhone Duo simulator (iOS 27.2, Xcode 27.1). The Watch app and complications built with the zone walk page. No compiler warnings; the extension version warning is gone and only the `UIDeviceFamily` note remains. xtool 1.24.0 wrote `Stride.app` with both extensions and a 16 MB ipa. `feature/stride-pro` was fast-forwarded to it, so `~/run.sh` builds it.
- **Screenshots** of `6dd2a68` and `29cf895` (runs [48956648372](https://github.com/bodhidwyer/project-go-ios/actions/runs/48956648372) and [48961111177](https://github.com/bodhidwyer/project-go-ios/actions/runs/48961111177), iPhone 18 Pro on iOS 27.2 and Apple Watch Ultra 4, Debug with fixture data): the paywall in both themes, zone walks locked and unlocked, challenges, routes and the Watch zone walk page all lay out correctly. Routes shows its Health error on the simulator, which has no recorded walks or route access.
- **Fixed from the first pass** (`29cf895`): six tabs had put You and Coach under More, so AR moved into Tools and the bar is Today, Trends, Tools, You and Coach. The Today focus card said "0 to go" after the goal; it says "Goal done". Route errors get Try again. The Watch screenshot step had too little time for more than one shot.
- **Built on `29cf895`:** run [48961109110](https://github.com/bodhidwyer/project-go-ios/actions/runs/48961109110), 109 of 109 kit tests and 46 of 46 app tests, Watch built, no compiler warnings. `feature/stride-pro` is at this commit plus this note.
- Not done: nothing from this pass has been tried on the phone yet, the products aren't in App Store Connect, and zone walks need a real Watch.

## ChatGPT merge (2026-12-12, branch `feature/stride-pro`)

ChatGPT's changes sat uncommitted in the owner's Windows checkout on top of `2889510`. They were saved as `e37688f` on `chatgpt/snapshot-2026-12-12`, then merged onto the Geist commit `99964a6` as `9706692`. Handoff: [[Lead - ChatGPT merge]].

- Conflicts: `Tokens.swift` kept Geist and dropped Avenir Next. The API-key coach setup screen stayed removed, as ChatGPT left it. The Store page took ChatGPT's Stride Plus text (since replaced by the Plus paywall, `9562182`). The feature matrix kept the Mac-verified status lines.
- ChatGPT's new text styles were moved onto `Font.app` (Store, Progress calendar, Plan presets, Watch walk timer). SF Symbols stay on the system font.
- Two Watch build errors that the Linux xtool build couldn't catch: the water complication used `VolumeFormat`, which the complications target didn't compile (`project.yml` now includes it), and the walk timer formatted an `Int` as a time (it formats a `Duration` now).
- Missing data: the water complication and the Today focus card showed 0 when Health hadn't answered. They show a dash or say the count isn't in yet.
- Calendar-aware water reminders stop at 48 one-off requests, so iOS's 64-request limit can't push out the streak and wind-down reminders.
- **Built on `0a6b892`.** Test run [48929725899](https://github.com/bodhidwyer/project-go-ios/actions/runs/48929725899) on the `xcode-27` runner (macOS 27, Xcode 27.1): 90 of 90 kit tests and 46 of 46 app tests passed on the iPhone Duo simulator (iOS 27.2). The Watch app and complications built. No compiler warnings. The `package` job built the package for iOS with SwiftPM (0 warnings) and xtool 1.24.0 wrote `Stride.app` with `StrideShare.appex` and `StrideWidgets.appex`, then a 14 MB Release `Stride.ipa`. This covers the paywall commit `9562182`; later commits on the branch need their own run.
- The owner's WSL copy `~/ProjectGo` is now a git clone tracking `feature/stride-pro`, so `~/run.sh` pulls before it builds. The old copy is in `~/ProjectGo.before-git-2026-12-12`.
- Not done: nothing has been installed on the phone since the merge, and none of ChatGPT's new screens have been seen in screenshots yet.

## Feature expansion (2026-12-10)

- Read the Obsidian vault and checked the source ZIP against the checkout. `Stride-source.zip` matched 322 checked-in files except the README and motion token file changed in this work, plus its dated handoff note. The older `ProjectGo-xtool.zip` predates the Stride rename; the simulator app is the old Project GO build. `Stride.ipa` is version 1.0.0, build 1, minimum iOS 26.0, with the widget and share extensions.
- What ChatGPT recorded about its own pass is below as it wrote it, except that the font is Geist now, not Avenir Next.
- The coach no longer needs a user or developer API key. It calls Apple's on-device Foundation Models only when available and uses local topic tips otherwise. The first launch removes the old unused Anthropic key from Keychain. Health-context sharing remains an in-app opt-in and never leaves the device. See [[ADR-0004 Scores and the AI coach]].
- `docs/product/feature-expansion.md` tracks 60 additions over five phases: 35 free and 25 Plus. Twenty-two of the 25 Plus features are built behind the supporter entitlement. StoreKit purchase UI is enabled for the non-consumable product; App Store Connect still needs the product record and release metadata. See [[docs/engineering/App Store submission pack]].
- Wearables use native Apple Watch support and Apple Health as the iPhone bridge for third-party brands. The app includes a setup/troubleshooting page; direct connectors and Android support remain a separately scoped roadmap because vendor APIs vary. See [[docs/engineering/Wearable compatibility]].
- The on-device model requires compatible Apple Intelligence hardware, Apple Intelligence enabled, and model assets ready. The earlier test reports apply to their recorded commits; no test suite was run on these edits.
- The latest WSL build wrote `xtool/Stride.app` and compiled `StrideWidgets.appex` and `StrideShare.appex`. The iOS widgets include dedicated Steps and Water, combined Steps + Sips, Lock Screen quick-add, selectable large-widget stats and Plus color packs. The new Wearables setup screen and local backup exclusions compile. The build did not build the Xcode-only Watch app or complications; Watch timer changes remain source-only until the Xcode build is available.
- App Store source prep now includes the in-app privacy-policy link, `PRIVACY.md`, English listing copy and review notes in [[docs/engineering/App Store submission pack]]. The binary still needs the App Store Connect product record, public URL after this branch is pushed, current-device marketing screenshots, app privacy questionnaire, and signed TestFlight/device review.

## Latest verified build

Commit `a657e74` on `feature/stride-pro`: background refresh ([PR 13](https://github.com/bodhidwyer/project-go-ios/pull/13)) on top of the App Store IPA step ([PR 12](https://github.com/bodhidwyer/project-go-ios/pull/12)), 2026-12-12.

- Run [48992506700](https://github.com/bodhidwyer/project-go-ios/actions/runs/48992506700) on the `xcode-27` runner (macOS 27, Xcode 27.1, Swift 6.4): 115 of 115 kit tests and 46 of 46 app tests passed on the iPhone Duo simulator (iOS 27.2), the Watch app and complications built, no compiler warnings. The `package` job passed the check script, shellcheck and the 12 `appstore_ipa` tests, and xtool built the app with both extensions.
- On the owner's PC, `~/run.sh --ipa` at `3a51d1f` (the same App Store step) ran twice end to end: a signed 3.3 MB `xtool/Stride-AppStore.ipa`, `rcodesign verify` clean and `xtool upload --check` reporting no errors. It hasn't been uploaded. Details in [[Lead - App Store ipa from Linux]].

Before that, the last fully reviewed build with screenshots was `a909372`, the motion pass ([PR 1](https://github.com/bodhidwyer/project-go-ios/pull/1)): run [48238448761](https://github.com/bodhidwyer/project-go-ios/actions/runs/48238448761), screenshots [48243856330](https://github.com/bodhidwyer/project-go-ios/actions/runs/48243856330), reviewed in [[Lead - motion review fixes]]. The latest screenshots are from `29cf895` on 2026-12-12 (run [48961111177](https://github.com/bodhidwyer/project-go-ios/actions/runs/48961111177)), reviewed in [[Lead - Stride Plus]] and the Stride Plus section above.

## Website (2026-12-12, branch `claude/project-thread-4yj2v3`)

A marketing page, privacy policy and support page in `web/`, plain HTML and CSS with Geist self-hosted. `.github/workflows/pages.yml` deploys it to GitHub Pages once Pages' source is set to GitHub Actions. Checked in headless Chromium at 1440 px and on an iPhone 15 Pro profile: no console errors, no CSP violations, no sideways scroll. Not yet deployed. Details in [[Lead - Stride website]].

## Stride (2026-12-09, branch `feature/stride`, [PR 4](https://github.com/bodhidwyer/project-go-ios/pull/4))

The owner has a paid Apple Developer team now and asked for an App Store-ready app with most of the iPhone's system features. They named it Pulse, then renamed it **Stride** a few seconds later. PR 4 contains PR 2 and PR 3 and replaces both. Handoffs: [[Windows - Pulse upgrade]] (app code, written and built with xtool on the owner's PC) and [[Lead - Stride Mac build and release]] (Xcode build, icons, TestFlight).

- New Tools and AR tabs, onboarding with permission pages, and a Face ID-locked section under You. Each system feature sits in `Sources/Stride/Features/<Name>/` behind a protocol. `Configuration/Capabilities.swift` lists every capability, and Tools > Capabilities shows it in the app.
- Two app extensions that xtool builds as well as Xcode: `StrideWidgets` (small status widget and the walk Live Activity) and `StrideShare` (share extension). Shared code lives in `StrideShared`.
- Bundle IDs `dev.projectgo.stride`, `.widgets` and `.share`; App Group `group.dev.projectgo.stride`; in-app purchase `dev.projectgo.stride.supporter`. The Xcode build adds `.healthwidgets`, `.watchkitapp` and `.watchkitapp.complications`.
- App Store uploads go through the `testflight` input on `ios.yml` ([[App Store release]]). The team ID and the API key live in GitHub secrets only.
- **Built on `16efc33`.** Test run [48400559348](https://github.com/bodhidwyer/project-go-ios/actions/runs/48400559348) on the `xcode-27` runner (macOS 27, Xcode 27.1, Swift 6.4): 90 of 90 kit tests and 46 of 46 app tests passed on the iPhone Duo simulator (iOS 27.2), including the four new `FeatureFakesTests`. The Watch app and complications built. One compiler warning: an unused result in `Tests/StrideTests/FeatureFakesTests.swift:27`. The `package` job passed the check script and shellcheck, built the package for iOS with SwiftPM with no warnings, and xtool 1.24.0 wrote `Stride.app` with `StrideShare.appex` (share services) and `StrideWidgets.appex` (WidgetKit), then a 10 MB Release `Stride.ipa`.
- Seven dispatches between 14:04 and 20:25 UTC never got a Mac ("The job was not acquired by Runner of type hosted even after multiple attempts"). The eighth, at 20:41, started within eight minutes.
- **On the owner's PC** (WSL, Swift 6.4.3, xtool 2.0.0-beta.2, iOS 27.1 SDK): Debug build of `5a273d7` passed with both extensions; `2889510` signed with the owner's team; `run.sh --ipa` wrote a 3.8 MB `Stride.ipa` with both extensions. Not installed yet, because the phone wasn't plugged in.
- xtool's password login signs the free way even on a paid team: `XTL-` prefixed IDs, 7-day profiles, only HealthKit and App Groups. That's why the App Group is now worked out from the bundle ID at runtime. Push, NFC and WeatherKit need xtool's API key login or the TestFlight build.
- The TestFlight job hasn't run. It needs the owner's App Store Connect setup and the four secrets.

## xtool package (2026-12-09, branch `feature/xtool`, [PR 2](https://github.com/bodhidwyer/project-go-ios/pull/2))

The owner wants to install the app on their own iPhone from Windows 11, through WSL2 and [xtool](https://github.com/xtool-org/xtool), with a free Apple ID. See [[ADR-0006 A Swift package for xtool]].

- The repo root is now a Swift package (`Package.swift`, `xtool.yml`, `Info.plist`, `ProjectGo.entitlements` with HealthKit). App code moved from `App/` to `Sources/ProjectGo/`. `project.yml` follows the move, so the Xcode build of the app, Watch app, widgets and tests is unchanged.
- SwiftData is gone, because the Linux toolchain can't expand its macros. The water log and walking plans are JSON files written through `RecordFile`. `HydrationStoreTests` and `PlanStoreTests` were rewritten for it, with relaunch round trips, and `RecordFileTests` is new.
- `run.sh` attaches the iPhone through usbipd, starts usbmuxd, checks Swift, xtool and the iOS 27 SDK, pulls and runs `xtool dev`. `tools/xtool/check-package.sh` stops anything Linux can't build from creeping into `Sources/`.
- `ios.yml` has a new `package` job that runs the check script and shellcheck, builds the package for iOS with SwiftPM, and builds it with `xtool dev build`.
- **Built on `378fa6e`.** Test run [48304063548](https://github.com/bodhidwyer/project-go-ios/actions/runs/48304063548) on the `xcode-27` runner (macOS 27, Xcode 27.1, Swift 6.4): 90 of 90 kit tests and 42 of 42 app tests passed on the iPhone Duo simulator (iOS 27.2), including the rewritten `HydrationStoreTests` and `PlanStoreTests` and the new `RecordFileTests`. The Watch app built, with no compiler warnings. The `package` job passed the check script and shellcheck, built the package for `arm64-apple-ios26.0` with SwiftPM with no warnings, and xtool 1.24.0 ran `xtool dev build`, which wrote a `ProjectGo.app` with the entitlements applied and both Health usage strings in its Info.plist. This is xtool on macOS with Xcode's toolchain. The Linux toolchain on the owner's PC hasn't built it yet, and the app hasn't run on a phone.
- Before that, four dispatches between 09:27 and 10:20 UTC never got a Mac. GitHub ended three with "The job was not acquired by Runner of type hosted even after multiple attempts" and the first was cancelled after 15 minutes in the queue. The same label picked up jobs straight away at 12:40.
- The xtool build is iPhone only. It has no Watch app or widgets, and no Siri or Shortcuts actions, because App Intents metadata needs Xcode. Live weather needs the paid program.

## How builds run

The repo has been public since 2026-12-09, the owner's choice, so GitHub's standard Mac runners cost nothing. Before that, the account's $12 of monthly compute ran out on 2026-12-08 and GitHub stopped starting Mac jobs. Being public means nothing private can go in the repo: no keys, health data or personal details.

Cold launches on the runners take anywhere from 4 to 60 seconds. `motion.yml` and `screenshots.yml` launch the app once to warm it up, then wait for a first-frame marker that Debug builds write instead of sleeping a fixed time. See [[motion-system]].

## Polish fixes (`b9dbfbb`, built with the motion pass)

- The Today walk card used the base step goal while the Plan screen used the plan's target, so the two suggested different walks for the same time. Both now ask `PlanStore.stepTarget(on:goal:)`.
- A single walk is capped at an hour. Walk windows now carry the steps they add and say so when one walk isn't enough, instead of claiming it covers the rest.
- The plan builder opens on a target above what the user already walks and won't start a flat plan. The sample plan ramps for the same reason.
- The day strip on Today runs to the screen edges, so the first day no longer looks clipped.
- The sleep card says "Asleep 11:00 PM to 6:01 AM", so it no longer seems to disagree with the stage chart, which can run on into time spent awake in bed.
- Week and month recap cards show the current streak.
- Trend comparisons for steps, water and strain leave out today's unfinished total.
- A short last row of badges is centred, and empty days in the streak grid show up on dark glass.
- Six new tests: three for walk windows, two for the planner, one for `PlanStore`.

## Motion pass (2026-12-08 and 09)

The owner asked to "improve animation a bunch". Built, filmed and reviewed frame by frame over three rounds on 2026-12-09, then merged. The review fixes are in [[Lead - motion review fixes]]. Details in [[motion-system]].

- Screens arrive in reading order, and Today's three rings fill one after another.
- Today's rings, water card, walk card and streak pill zoom into their screens and shrink back on the way out.
- Selection pills glide between days, water servings and Trends measures.
- Lines draw on and bars grow on every chart. Trends slides between periods.
- The water globe runs on one clock: a falling drop, a ripple, a springy rise and a slosh that settles.
- Goals reached get a checkmark pop, a pulse and the success haptic.
- Streak count and grid, medal shine and turn, coach bubbles and typing dots, onboarding rings.
- Everything respects Reduce Motion. Debug builds take `-PGDemo` scripts, and `motion.yml` films them to the `qa-motion` branch.
- After the first films: scoring moved off the main thread (it froze launch for about a second), late data now rolls and fills in rather than jumping, Trends cross-fades between measures, and loading shows as loading everywhere instead of "No data".

## Polish pass (2026-12-08)

The owner said the rebuild was better but had "miles for improvement", and asked that sample data stop asking for Apple Health. What changed:

- Sample data loads straight away and skips every Apple Health prompt.
- Score rings are gradient arcs with a lit tip, and the numbers count up. Both respect Reduce Motion.
- Today has a two-week day strip for looking back, a timeline of the day, and an hourly step chart with a pace line.
- Score screens show heart rate coloured by zone, HRV and resting heart rate against their usual range, a bedtime chart, and workouts found from heart rate. See [[ADR-0005 Workouts, intensity and scores off the phone]].
- Onboarding, Trends (seven measures), Water (a liquid globe) and You (a stats header) were redone.
- A new Scores widget for the Home and Lock Screens, and restyled Steps and Water widgets. The Watch has pages for scores, steps and water, and a Recovery complication. Scores reach both from the phone, stamped with the day.
- Streak, Achievements and Recap were rebuilt, and the share card carries the scores.
- New app icon: one glowing ring in light, dark and tinted, plus the Watch. The source is in `tools/icon/`.

## Liquid Glass (2026-12-08)

Builds run on GitHub's `xcode-27` runner (macOS 27, Xcode 27.1, iOS 27 SDK), and the minimum is iOS 26 and watchOS 26.

- The tab bar, navigation bars and sheets are system glass. The tab bar shrinks on scroll, and on iOS 27 Coach sits apart as a prominent tab.
- Cards, buttons, chips, the streak pill and the coach input all use `glassEffect`, through `glassSurface` in `Sources/ProjectGo/DesignSystem/Glass.swift`.
- Every screen has a soft tinted backdrop (`AmbientBackdrop`), so the glass has colour behind it to bend. It switches off with Reduce Transparency.
- The screenshot workflow skips two-screen iPhone simulators, because simctl can't choose a display for them.

## Rebuild (2026-12-08)

The owner found the first build generic and asked for Bevel's level.

- Today is a score dashboard: Sleep, Recovery and Strain rings, a plain-language read of the day, then steps, water, energy, vitals and the next walk. Each ring opens a detail screen with history and what went into the number. See [[ADR-0004 Scores and the AI coach]].
- AI coach tab with a local Apple Foundation Model path and topic-based fallback; see the 2026-12-10 feature expansion note above.
- One look in light and dark instead of four themes. Four tabs instead of five.

## Found and fixed by visual QA

- Motion pass, three rounds of clips: a one-second main-thread stall at launch, rings filling together, counts jumping, a colour snap when Trends changed measure, "No data" lines on six screens while data loaded, a score screen's backdrop shrunk to a stripe, and the Health card flashing up for connected users.
- Polish pass, three rounds: a badge with no symbol (SF Symbols number circles stop at 50), a streak list that ran on, labels cut off ("Resting heart r...", "Longest stre..."), Watch rings touching the edge of the 49 mm screen, axis labels like "N 25", and "8h 0m".
- Rebuild: the sleep stage timeline drew thin lines instead of blocks.
- Earlier: launch crash from main-actor callbacks, theme contrast, Insights axis (see git history and [[QA 2026-12-08]]).

## Not verified

- Picking another day on Today can hitch for up to half a second in the Debug build on the CI simulator, as it did before the motion pass. Not profiled; a Release build on a phone may not show it.
- The zoom transitions on iOS 26, where swiping back while the zoom is still animating can leave the source card blank (Apple FB21078443). Reports on Apple's forums say it only happens on devices, not the simulator, and was still there in iOS 26.3. Apple hasn't given a fix or a workaround, so CI can't check it.
- Anything on a real iPhone or Watch: HealthKit permissions, real step data, widgets on a Home Screen, Siri phrases, complications. Needs a device and an Apple Developer team.
- WeatherKit: needs the capability on a paid Apple Developer team. Without it the app falls back to sun times only, which is by design.
- Sleep, recovery and strain on real nights and workouts. The fixtures prove the screens work, not that the numbers match how someone feels.
- Foundation Models behavior on a supported physical iPhone. The model may be unavailable until Apple Intelligence is enabled and its assets finish downloading.
- Background refresh on a real iPhone and Watch: when iOS and watchOS actually run it, and whether xtool's App ID grants HealthKit background delivery.

## Next

1. On the owner's iPhone: see background refresh run ([[ADR-0007 Background refresh]]), and check the iOS 26 zoom swipe-back case on a device.
2. App Store: add the App Group to all three App IDs and make App Store profiles for `.widgets` and `.share`, so `run.sh --ipa` can keep the extensions. Then upload with `xtool upload xtool/Stride-AppStore.ipa --wait`, or set the four TestFlight secrets for the Xcode route ([[App Store release]]).
3. Product film: first cut done (`video/`, 60 s, 1080 × 1920). Refresh it after device testing.

## Decisions

- Mac route: GitHub Actions for builds, tests and screenshots. Revyl kept as an option for interactive testing (owner's choice, 2026-12-07).
- [[ADR-0001 XcodeGen and a domain package]]
- [[ADR-0002 Rule-based walking planner]]
- [[ADR-0003 Shared state for widgets, Siri and Watch]]
- [[ADR-0004 Scores and the AI coach]]
- [[ADR-0005 Workouts, intensity and scores off the phone]]
