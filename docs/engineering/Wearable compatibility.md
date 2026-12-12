---
type: engineering
updated: 2026-12-11
tags: [wearables, healthkit, product]
---

# Wearable compatibility

## iPhone approach

Stride reads HealthKit data on iPhone. This gives a no-cost, on-device import path for any watch, ring, band or companion service that writes supported categories into Apple Health and for which the person grants Stride read access. Stride does not pair directly to third-party watches or require a vendor password. The new **You > Apple Health > Wearables** page explains both Stride's Apple Watch app and the Apple Health bridge, plus the main sync/prioritization troubleshooting steps.

The bridge is data-type and vendor dependent. A brand may sync steps but not sleep stages or detailed workout heart rate; its phone app may need to sync in the foreground; Apple Health can prioritize one source when multiple devices write the same type. Stride must not claim that every brand or metric is supported just because Apple Health exists.

Examples verified from vendor documentation:

- [Garmin Connect can share selected categories to Apple Health](https://support.garmin.com/en-PH/?faq=lK5FPB9iPF5PXFkIpFlFPA&productID=125677). Garmin says Connect sends supported data to Apple Health, does not import data back from Apple Health, and may need to be in the foreground to finish a sync.
- [Oura supports an Apple Health integration](https://support.ouraring.com/hc/en-us/articles/360025438734-Apple-Health-Integration), with specific data types and availability dependent on ring generation, membership and settings.
- [Samsung Health Data SDK is Android-only](https://developer.samsung.com/health/data/overview.html). Its Android SDK requires Samsung Health; distribution access is partner-controlled and registered to a package name/signature.

## Watch platforms

- **Apple Watch:** native watchOS app, Health data, water logging, walk timer and complications. Xcode/macOS CI must build the complete Watch bundle and a current Apple Watch must be used for release review.
- **Other watch operating systems:** an iOS app cannot install a Wear OS, Garmin, Fitbit or Galaxy Watch app. On iPhone, their companion app must export usable information to Apple Health, or the vendor must offer a suitable iOS API. A separate Android app would be required for Android health hubs and platform-specific watch apps.

## Phased coverage plan

1. **Ship now:** Apple Health bridge and native Apple Watch experience. Keep core import, source permissions and basic watch support free.
2. **Improve diagnostics:** use a user-authorized HealthKit source query to show which apps have written each supported metric, last available sample date, and clear permission/sync troubleshooting. Never infer a brand supports all categories.
3. **Evaluate Android:** a native Android companion could use Health Connect for supported sources, subject to its permissions and Play declarations. Samsung's SDK is a separate Android integration that requires Samsung partner registration and a signed package.
4. **Consider direct vendor connectors only after demand and approval:** Garmin's Connect Health API is enterprise access; other vendors may require OAuth registration, data-processing agreements, cloud hosting and support. Do not promise zero-cost direct integrations or ask users for vendor passwords.

## Product and revenue constraints

Keep compatibility and data export clear in the free tier. Plus can fund deeper on-device insights, custom dashboards/widgets and plan personalization without locking a user's own wearable history away from them. Revenue depends on acquisition, conversion, retention, support load, price and regional availability; no code change can promise a specific amount.
