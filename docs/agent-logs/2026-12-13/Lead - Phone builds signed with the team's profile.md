---
type: handoff
date: 2026-12-13
tags: [handoff, stride, xtool, signing]
---

# Phone builds signed with the team's development profile

**Why:** the owner asked on 2026-12-13 for `xtool dev` debug builds to sign with their paid team and the development profile they already have for `dev.projectgo.stride`, so phone builds get push, NFC and WeatherKit, and for the free-profile signing path to be removed. Decision record: [[ADR-0008 Phone builds signed with the team's profile]].

## What changed

| File | Change |
|---|---|
| `tools/xtool/dev_sign.py` | New. Takes the `Stride.app` from `xtool dev build`, picks a development profile per bundle (extensions without one are left out), checks expiry, one team, the plugged-in iPhone and the certificate, works out entitlements from `Stride.entitlements` and the extensions' files, stops on any the profile lacks (`--allow-missing` to sign without them), embeds the profiles, signs with rcodesign and writes `xtool/Stride-Dev.ipa`. |
| `tools/xtool/test_dev_sign.py` | New, 14 tests with a stand-in rcodesign: full run, missing capability stops, `--allow-missing`, absent `healthkit.access`, App Store profile refused, iPhone not in profile, team check, two teams, certificate not in profile, expired profile, missing key, frameworks signed first, unsigned mode, same output twice. |
| `tools/xtool/appstore_ipa.py` | Shared helpers moved out of `run()`: `certificate_der`, `sign_bundles` (now also signs `Frameworks/` before their bundle). `signing_entitlements` sets `get-task-allow` from the profile and skips an empty requested list the profile doesn't know. App Store output is unchanged; its 12 tests pass. |
| `run.sh` | Phone builds: `check_signing` before the build, then `xtool dev build`, `dev_sign.py` and `ideviceinstaller` (installed from apt if missing; handles the old `-i` and the new `install` syntax). `--all-capabilities` and the `xtool auth login` retry are gone; `--allow-missing-capabilities` is new. |
| `xtool.yml` | `entitlementsPath: Stride.entitlements`; comments say to use `run.sh`. |
| `Stride.sideload.entitlements` | Deleted. |
| `tools/xtool/check-package.sh` | Checks `dev_sign.py` exists and that `xtool.yml` uses `Stride.entitlements`. |
| `.github/workflows/ios.yml` | The `package` job runs `test_dev_sign.py` and runs `dev_sign.py --unsigned` on the debug app with a stand-in development profile. |
| `README.md`, entitlements comments, `project.yml` comment | "Signing phone builds" replaces "NFC and weather on phone builds". |

## Verified

- `test_dev_sign.py` 14 of 14 and `test_appstore_ipa.py` 12 of 12 locally (Python 3.12); removing the iPhone check or the missing-capability stop makes their tests fail.
- shellcheck 0.11.0 clean on `run.sh` and `check-package.sh`; `check-package.sh` passes.
- CI and the owner's PC: see [[PROJECT_STATUS]].

## Not verified

- A real install. The PC had no development profile, development certificate or key when this was written, and its App ID didn't have NFC, WeatherKit or the App Group.
- `ideviceinstaller` through Apple's service on Windows. It uses the same libusbmuxd route as xtool, which works, but hasn't been run there.
