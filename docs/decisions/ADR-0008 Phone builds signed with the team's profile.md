---
type: decision
status: accepted
date: 2026-12-13
tags: [decision, xtool, signing, iphone]
---

# ADR-0008: Phone builds signed with the team's development profile

## Context

Until now `~/run.sh` installed with `xtool dev`, which signs through xtool's own provisioning: it registers `XTL-<team>.`-prefixed App IDs and makes a profile for them on every run. Those profiles never granted NFC Tag Reading or WeatherKit, so phone builds signed with a reduced `Stride.sideload.entitlements` and the NFC reader and the hourly forecast didn't work on the owner's iPhone.

On 2026-12-13 the owner, who has a paid team, a registered iPhone and a development profile for `dev.projectgo.stride`, asked for debug builds to sign with that team and profile and get the full entitlements, and for the free-profile signing path to go.

xtool can't do that by itself. In xtool's `main` (27c3022, read on 2026-12-13), `IntegratedInstaller.install` always calls `signInPlace`, so `AutoSigner` provisions an `XTL-` profile and signs the app again before installing. `xtool.yml` has no setting for a profile, and no flag or environment variable skips the step. Only `xtool dev build` without `--sign` leaves the app alone (signed ad hoc with the entitlements).

## Decision

- `run.sh` runs `xtool dev build`, then `tools/xtool/dev_sign.py` signs the app with the team's development profile and Apple Development certificate through rcodesign, then `ideviceinstaller` (libimobiledevice, from Ubuntu's archive) installs the signed `.ipa` without touching it. It goes through the same usbmuxd as before, including Apple's service on Windows.
- The app signs with `Stride.entitlements`, the same file as the Xcode build. If a profile doesn't grant something it asks for, `dev_sign.py` stops and names it, because iOS would refuse the install. `--allow-missing-capabilities` is the deliberate way past that.
- Extensions without their own development profile are left out, with a note.
- The team ID comes from the profiles and never goes into the repo. `STRIDE_TEAM_ID`, if set locally, is checked against them.
- `Stride.sideload.entitlements`, `--all-capabilities` and the `xtool auth login` step for phone builds are gone. `xtool auth login` is still how `xtool upload` signs in.

## Consequences

- Phone builds have push, NFC, WeatherKit, the App Group and HealthKit background delivery, as long as the App IDs and profiles have them.
- The owner keeps four things on the PC: the development profile(s), the `.cer`, its private key and rcodesign. Profiles last a year, and must be downloaded again after any change to the App ID's capabilities.
- Without `.widgets` and `.share` development profiles, phone builds have no widgets or share sheet. With xtool's own signing they did.
- `run.sh` no longer opens the app after installing; ideviceinstaller can't launch apps on current iOS.
- `xtool dev` run on its own still uses xtool's `XTL-` signing. Only `run.sh` follows this decision.
