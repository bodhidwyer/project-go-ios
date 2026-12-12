---
type: release
updated: 2026-12-11
tags: [app-store, release, privacy]
---

# App Store submission pack

This is the repository-side release pack for Stride. It prepares the listing and review notes; App Store Connect ownership, agreements, screenshots from a current device, and the final review submission still happen in the developer account. This source branch must be pushed before the policy URL is public.

## Listing copy (English)

- **Name:** Stride
- **Subtitle:** Walking, sleep and recovery
- **Promotional text:** Build a steadier walking routine with Apple Health trends, thoughtful reminders, and progress widgets. Your health data and Coach stay on your devices.
- **Keywords:** walking,steps,hydration,sleep,recovery,streak,activity,wellness,reminders
- **Primary category:** Health & Fitness
- **Privacy policy URL:** `https://github.com/bodhidwyer/project-go-ios/blob/feature/stride/PRIVACY.md`
- **Support URL:** `https://github.com/bodhidwyer/project-go-ios/issues`
- **Copyright:** `2026 bodhidwyer` (confirm the legal copyright owner before submission)

### Description

Make everyday movement easier to notice and easier to keep up.

Stride brings your steps, water, sleep and recovery into one calm, useful view. Connect Apple Health to see your daily progress, understand longer-term patterns and make a walking plan that fits your routine.

Use Stride's Apple Watch app and complications, or bring supported data from another watch or ring through Apple Health when its iPhone companion app shares those categories.

**See your day clearly**
- Track steps, distance, active energy, floors, water and sleep alongside your goals.
- Follow weekly trends, streaks, personal records and recovery signals.
- Keep your Home Screen and Lock Screen useful with steps, water and combined progress widgets.

**Build a routine that fits**
- Set daily goals and reminders, including quiet hours and optional calendar-aware water reminders.
- Save walking plans, check local walk conditions and use the walk timer on Apple Watch.
- Review sleep, movement and recovery patterns over time.

**Private by design**
- No account and no advertising.
- Health data is processed on your devices. The Coach uses Apple's on-device model when available and local guidance otherwise; it does not call a cloud AI API.
- Location is only used when you choose map or local forecast features. Forecast requests use Apple's WeatherKit service.

Stride is a general wellness app, not a medical device. Its scores and suggestions are informational and are not medical advice or a diagnosis. Use your own judgment and talk with a qualified health professional about health concerns.

Stride is free to use. Stride Plus is optional and adds deeper insights, saved plans, route history, private challenges, heart-rate zone walks on Apple Watch and widget customization. It's available monthly or yearly, with a free trial where offered, or as a single lifetime purchase. Prices are shown by Apple in the app. Subscriptions renew automatically until cancelled in your Apple Account settings.

## Review notes

Stride does not require an account. Review the app using a fresh install and grant Health access if you want to see live Apple Health data; without permission, the app remains usable with empty/limited health panels. Location, Calendar, camera, Photos, Bluetooth and NFC are optional and are requested only when their feature is opened. Stride Plus is sold three ways: the auto-renewable subscriptions `dev.projectgo.stride.plus.monthly` and `dev.projectgo.stride.plus.yearly` (one subscription group, "Stride Plus") and the non-consumable `dev.projectgo.stride.plus.lifetime`. Create and submit all three in App Store Connect with the binary so they can be reviewed. The older non-consumable `dev.projectgo.stride.supporter` still unlocks Plus for anyone who bought it, but the app no longer sells it. Purchases restore through Restore purchases on the paywall, and subscribers get Manage subscription there. The Debug build has a switch to unlock Plus for testing; Release builds don't include it.

Coach conversations and any health summary used by the Coach are processed on device. When local Foundation Models are unavailable, Coach uses bundled rules and tips. No cloud AI key or backend is required.

## Privacy questionnaire preparation

Use the policy and verify the actual release binary before answering App Store Connect. The app reads Health & Fitness categories (steps, walking/running distance, active energy, flights climbed, water, sleep, heart rate, resting heart rate, HRV, and date of birth when granted). It also accesses location for maps/solar calculations and sends coordinates to Apple WeatherKit only for a requested forecast. The publisher does not run analytics, ads, an account system, or a backend collecting this information. Confirm Apple's current definitions for data processed by Apple services and answer for every shipped extension and platform. Update the answers whenever behavior changes.

## Submission checklist

- [ ] Push this release branch so the in-app and App Store privacy-policy URL is publicly reachable.
- [ ] Confirm the legal copyright owner and support contact route.
- [ ] In App Store Connect, create the app using bundle ID `dev.projectgo.stride`; accept current agreements and confirm all app/extension identifiers and capabilities.
- [ ] Create the subscription group "Stride Plus" with `dev.projectgo.stride.plus.monthly` and `dev.projectgo.stride.plus.yearly` (yearly is the plan the paywall marks Most popular; add an introductory free trial if wanted, and the paywall will offer it), plus the non-consumable `dev.projectgo.stride.plus.lifetime`. Give each a localized name, description, price and review screenshot, then make them available for review. Leave `dev.projectgo.stride.supporter` as it is so earlier buyers keep Plus.
- [ ] Add the Terms of Use (Apple's standard EULA unless you write your own) and the privacy policy link to the app description or metadata, as Apple requires for auto-renewable subscriptions. The paywall links to both.
- [ ] Complete App Privacy answers against the release binary and this policy; provide the public policy URL.
- [ ] Complete age rating, export compliance, content rights, category, availability, pricing and contact metadata.
- [ ] Capture at least one real app screenshot for the current iPhone Dynamic Island medium display size. Add iPad screenshots only if the app is changed to support iPad. Do not submit fixture/simulator QA images as product screenshots.
- [ ] Build and review the Xcode archive on Apple's current toolchain: iOS app, Health widgets, Share extension, Watch app and Watch complications. Check icons, launch screen, privacy manifests and embedded bundle IDs.
- [ ] Install the signed build through TestFlight on a supported iPhone and Apple Watch; check first launch, denied permissions, no network, purchase/restore, widget refresh, watch handoff, export/share, and Dynamic Type.
- [ ] Provide App Review with the review notes above and submit the app and IAP together.

The screenshots workflow under `.github/workflows/screenshots.yml` creates QA captures for layout review. They are not final marketing screenshots. The `testflight` job in `.github/workflows/ios.yml` builds and uploads only after GitHub's Apple signing secrets and App Store Connect records are configured.

## Apple requirements referenced

- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/): complete binary and IAP, working URLs, privacy policy in app and metadata, and HealthKit privacy.
- [App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/): disclose practices for the app and integrated services.
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications): required iPhone display size and image constraints.
- [Product page metadata](https://developer.apple.com/app-store/product-page/): name, subtitle, promotional text, description and keyword limits.
