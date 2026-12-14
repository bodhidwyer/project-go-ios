---
type: release
updated: 2026-12-14
tags: [app-store, release, privacy]
---

# App Store submission pack

Everything App Store Connect asks for, ready to paste. The listing was rewritten on 2026-12-14 after comparing Stride with the top 25 Health & Fitness apps on both stores ([[Competitor comparison 2026-12]]). Items marked **Owner** need a sign-in, a payment or a legal answer only the owner can give.

## Before the first upload

| # | Step | Who | State |
|---|---|---|---|
| 1 | Make the privacy and support pages live: merge the website ([PR 5](https://github.com/bodhidwyer/project-go-ios/pull/5)) and set Settings, Pages, Source to GitHub Actions. The app's paywall already links to `/privacy/`. Until then, use the fallback URL below. | Owner | Open |
| 2 | App Store Connect: New App, iOS, name, English (U.S.), bundle ID `dev.projectgo.stride`, SKU `stride-ios`. | Owner | Open |
| 3 | Paid Apps agreement, tax and banking (purchases don't load in TestFlight without it). | Owner | Open |
| 4 | App Group `group.dev.projectgo.stride` ticked on all three App IDs (app, `.widgets`, `.share`). | Owner | Open |
| 5 | In-app purchases, below. | Owner | Open |
| 6 | Four repository secrets for the TestFlight job: `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` ([[App Store release]]). | Owner | Open |
| 7 | First signed build: `gh workflow run ios.yml --ref main -f testflight=true -f testflight_export_only=true` to check signing without uploading, then the same without `testflight_export_only` to upload. | Claude, after the owner's go | Waiting on 6 |

## Listing (English, U.S.)

Field limits checked: name 30, subtitle 30, promotional text 170, keywords 100 bytes.

- **Name (26):** Stride: Walking & Recovery
  If App Store Connect says the name is taken, use "Stride Walk: Steps & Recovery" (29).
- **Subtitle (30):** Steps, sleep & a private coach
- **Keywords (95 bytes):** `pedometer,step counter,water tracker,hydration,strain,hrv,gps,route,hike,streak,readiness,habit`
  Words already in the name or subtitle (walking, recovery, steps, sleep, coach) are left out because Apple indexes those fields already.
- **Promotional text (149):** Walk with a plan, recover with a score, and ask a coach that never leaves your iPhone. Now records your walks with GPS and calls out every kilometre.
- **Primary category:** Health & Fitness. **Secondary:** Lifestyle.
- **Privacy policy URL:** `https://bodhidwyer.github.io/project-go-ios/privacy/` (fallback while the site isn't live: `https://github.com/bodhidwyer/project-go-ios/blob/main/PRIVACY.md`)
- **Support URL:** `https://bodhidwyer.github.io/project-go-ios/support/` (fallback: `https://github.com/bodhidwyer/project-go-ios/issues`)
- **Marketing URL:** `https://bodhidwyer.github.io/project-go-ios/`
- **Copyright:** 2026 and the legal name of the account holder. **Owner** to confirm the name.

### Description

Stride turns your steps, sleep and heart data into three plain scores every morning, then helps you walk, drink and rest to match.

RECORD YOUR WALKS
Tap Record a walk and Stride follows your route with GPS, calls out each kilometre or mile, and shows time and distance on your Lock Screen. Pause for a coffee and pick up where you left off. Every walk saves to Apple Health as a workout with its route.

KNOW HOW READY YOU ARE
Sleep, Recovery and Strain scores come from Apple Health and are worked out on your iPhone. Each score explains what went into it: hours asleep, resting heart rate, heart rate variability, and the effort of yesterday's walks and workouts.

WALKS THAT FIT YOUR DAY
Set a step goal for each day of the week, take rest days without losing your streak, and let Stride suggest the best time to walk around sunset and the forecast. Walking plans ramp up gently from what you already do.

A COACH THAT STAYS PRIVATE
Ask the Coach about your sleep, your plan or a sore week. It runs on Apple's on-device model where Apple Intelligence is available, and falls back to built-in tips everywhere else. No account, no cloud AI, nothing sent to us.

WATER, IN ONE TAP
Log a glass from the app, a Home Screen widget, the Lock Screen, Control Center or your Apple Watch. Reminders respect quiet hours and can pause during calendar events.

ON YOUR WRIST AND HOME SCREEN
Apple Watch app with scores, steps, water and a walk timer. Complications, Lock Screen and Home Screen widgets, and Live Activities while you walk.

STRIDE PLUS
Free Stride covers everything above. Stride Plus adds heart-rate zone walks on Apple Watch, route and pace history, private step challenges with friends, long-range trends, correlations, PDF and CSV reports, weekly and monthly AI write-ups, saved plans and widget styles. Choose monthly or yearly (with a free trial where offered), or pay once for lifetime. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period, in your Apple Account settings.

PRIVATE BY DESIGN
No account. No ads. No analytics. Your health data stays on your iPhone and in Apple Health.

Stride is a wellness app, not a medical device. Its scores and suggestions are for information only and aren't medical advice.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://bodhidwyer.github.io/project-go-ios/privacy/

### What's New (1.0)

First release. Record walks with GPS and spoken splits, wake up to sleep, recovery and strain scores, plan your walks, log water from anywhere, and ask a coach that runs on your iPhone.

### Screenshot captions

The App Store set comes from `screenshots.yml` with `set: appstore`, framed by `tools/appstore/frame_screenshots.py`. One run per device:

| Display | Simulator | Pixels | Required |
|---|---|---|---|
| 6.9-inch (Dynamic Island large) | iPhone 18 Pro Max | 1320 × 2868 | Yes, or 6.5-inch |
| 6.3-inch (Dynamic Island medium) | iPhone 18 Pro | 1206 × 2622 | Yes, at least one |
| iPhone Duo outer | iPhone Duo | 1398 × 2034 | Optional now, earns the Made for iPhone Duo badge; expected to be required from April 2027 |
| iPhone Duo inner | iPhone Duo, unfolded by hand in Device Hub | 2007 × 2853 | Optional, can't be captured in CI |
| Apple Watch | Watch Ultra | from the Watch step | Yes, because the app has a Watch app |

Headlines, in order: Know how ready you are; Scores that explain themselves; Walks that fit your day; A coach that stays private; Water in one tap; See the long run.

The captures use the Debug build's labelled sample data, because a simulator has no Health history. That's normal on the App Store as long as it shows the real app. **Owner**: if you'd rather show your own data, take the same six screens on your phone and run them through the framing script.

## In-app purchases

| Product | Type | ID | Suggested US price | Notes |
|---|---|---|---|---|
| Stride Plus Monthly | Auto-renewable, group "Stride Plus" | `dev.projectgo.stride.plus.monthly` | $4.99 | Level 1 in the group |
| Stride Plus Yearly | Auto-renewable, group "Stride Plus" | `dev.projectgo.stride.plus.yearly` | $29.99 | Same level; 1-week free trial as the introductory offer; the paywall marks it Most popular |
| Stride Plus Lifetime | Non-consumable | `dev.projectgo.stride.plus.lifetime` | $69.99 | |
| Supporter (legacy) | Non-consumable | `dev.projectgo.stride.supporter` | leave as is | Still unlocks Plus; not sold |

- Turn on **Family Sharing** for all three. It costs nothing and two direct rivals offer it.
- Each product needs a display name, a description, and a review screenshot (the paywall shot from `screenshots.yml` works).
- Submit them with the first binary, on the version page under In-App Purchases and Subscriptions.
- Prices are a recommendation from [[Competitor comparison 2026-12]]: under $5 a month draws the fewest price complaints, and $29.99 a year undercuts Gentler Streak ($39.99) and Bevel ($99.99). **Owner** decides.

## App Privacy answers

Answer **"No, we do not collect data from this app"**. Reasons, checked against the code on 2026-12-14:

- No account, analytics, advertising, crash-reporting SDK or third-party SDK of any kind. `Package.swift` has one dependency, the local `ProjectGoKit`.
- Health data, coach prompts, recorded routes, water logs and settings stay on the device and in Apple Health. Nothing is sent to a server the publisher runs, because there isn't one.
- WeatherKit gets coordinates when someone asks for a forecast. Apple processes that request for its own service; the publisher never receives it. Apple's guidance treats data that goes only to Apple's own frameworks this way.
- Private challenge links carry step totals inside the link a person chooses to share. The publisher never receives them.
- Every privacy manifest (app, both extensions, Health widgets, Watch app, complications) declares no tracking and no collected data.

Change these answers the day any of that changes.

## Age rating

Answer **None** everywhere except **Health or Wellness Topics: Yes** (Stride gives exercise and hydration suggestions). Medical or Treatment Information: No (Stride makes no diagnosis or treatment claims). No user-generated content, messaging, web access, advertising, gambling, contests or loot boxes; challenge links are private and carry only numbers. App Store Connect works out the rating from these answers; expect 4+ or 9+.

## Accessibility Nutrition Labels

For iPhone, tick what holds for the common tasks (log water, read today's scores, record a walk, ask the Coach). **Owner**: run through these once with VoiceOver on a phone before ticking, since the labels are a public claim.

| Feature | Answer | Basis |
|---|---|---|
| VoiceOver | Yes, after a check | Charts have accessible labels and data tables; walk metrics read as combined elements |
| Voice Control | Yes, after a check | Standard SwiftUI controls with visible labels |
| Larger Text | Yes | Geist styles are built on Dynamic Type text styles |
| Dark Interface | Yes | Light and dark themes |
| Differentiate Without Color Alone | Yes | Scores carry numbers and words, not only colour |
| Sufficient Contrast | Check first | Secondary text on glass cards is the risk |
| Reduced Motion | Yes | Every animation goes through `Motion.resolve` |
| Captions, Audio Descriptions | Not applicable | No video |

## Export compliance

`ITSAppUsesNonExemptEncryption` is `false` in `Info.plist`: Stride uses only Apple's system encryption (HTTPS, Keychain, Data Protection). App Store Connect won't ask again for builds with this key.

## Content rights

No third-party content. The Geist font ships under the SIL Open Font License (`Resources/Fonts/OFL.txt`), which allows bundling.

## EU trader status (Digital Services Act)

Required before the app can be offered in the EU. **Owner**: declare as a trader if you'll charge for Stride Plus (you will). Apple then shows your address, phone and email on the EU product page. If you don't want that public, leave the EU out of Availability for now.

## Review notes

Paste into App Review Information, Notes:

> Stride needs no account. On a fresh install, onboarding asks for Apple Health, notifications and location on the page that explains each; every page can be skipped, and the app stays usable with empty panels if Health is denied.
>
> Background modes: audio (spoken split times during a recorded walk), location and workout-processing (Today, Record a walk: an outdoor walking workout runs with the phone locked and saves its route to Apple Health), fetch (widgets refresh scores in the morning). To see a recorded walk, tap Record a walk on the Today tab, Start, walk a few metres outside, then End and Save walk.
>
> Stride Plus is sold as the auto-renewable subscriptions dev.projectgo.stride.plus.monthly and dev.projectgo.stride.plus.yearly (group "Stride Plus") and the non-consumable dev.projectgo.stride.plus.lifetime. Open any Plus feature (for example Trends, Challenges) to see the paywall; Restore and Manage subscription are on it. The older dev.projectgo.stride.supporter purchase still unlocks Plus for earlier buyers and isn't sold.
>
> The Coach runs on Apple's on-device Foundation Models where Apple Intelligence is available and uses built-in tips otherwise. No cloud AI service or key is used. Stride is a wellness app and makes no medical claims.

Contact: the owner's name, phone and email (**Owner**). No demo account is needed.

## Checklist on the build

- [ ] Signed build from the `testflight` job installs through TestFlight on the owner's iPhone and Watch.
- [ ] First launch, Health denied, no network, purchase and restore in the sandbox, widget refresh, Watch handoff, a recorded walk outside with the phone locked, spoken splits with music playing, Dynamic Type at the largest size.
- [ ] App Store screenshots taken for 6.9-inch and 6.3-inch, and the Watch.
- [ ] Privacy URL and support URL open in a browser.
- [ ] Submit the version with the three in-app purchases attached.

## Apple requirements referenced

- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- [Age ratings](https://developer.apple.com/help/app-store-connect/reference/age-ratings)
- [iPhone Duo screenshots and badge](https://aso.dev/app-store-connect/iphone-duo/)
