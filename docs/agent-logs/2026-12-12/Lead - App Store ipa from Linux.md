---
type: handoff
date: 2026-12-12
tags: [handoff, stride, xtool, appstore, signing]
---

# App Store .ipa from Linux

**Why:** the owner built xtool from `main` with the upload branch ([xtool PR 327](https://github.com/xtool-org/xtool/pull/327), `xtool upload`) and asked for `~/run.sh` to make an `.ipa` that passes its pre-check and App Store Connect. The pre-check reported no `CFBundleIconName`, no `Assets.car`, no `embedded.mobileprovision`, and warned about the missing Xcode keys (`DTXcode` and the rest).

## What changed

| File | Change |
|---|---|
| `tools/xtool/appstore_ipa.py` | New post-build step. It unpacks xtool's `.ipa` (keeping modes and refusing paths outside the archive) and copies in `Assets.car` and the loose icons, setting `CFBundleIcons` and `CFBundleIconName`. It stamps the Xcode keys into every bundle and embeds App Store profiles matched by bundle ID, leaving out extensions that have none. It works out the entitlements (the repo's, cut to what the profile grants, plus the profile's identifiers and `beta-reports-active`). Finally it signs with rcodesign (extensions first, then the app with `--exclude '**'`), zips the result and runs `xtool upload --check`. Standard library only. |
| `tools/xtool/test_appstore_ipa.py` | 12 tests on a fake `.ipa`, fake profiles, a fake SDK and a stand-in rcodesign. |
| `Resources/AppStore/` | `Assets.car`, `AppIcon60x60@2x.png`, `AppIcon76x76@2x~ipad.png`, `Info-AppStore.plist` (CFBundleIcons and the Xcode keys) and `SOURCE.txt`, all from Xcode 27.1 on GitHub's Mac (`appstore-assets` branch, built from `0cbbd89`). |
| `.github/workflows/ios.yml` | New `appstore_assets` input and job that produce the files above. The `package` job now runs the tests, then the script unsigned on xtool's real `.ipa` with a stand-in profile. |
| `run.sh` | `--ipa` pulls first, builds as before, then runs the script. It writes `xtool/Stride-AppStore.ipa`; `--unsigned` skips signing. The variables `STRIDE_DIST_CERT`, `STRIDE_DIST_KEY`, `STRIDE_PROFILES_DIR` and `STRIDE_BUILD_NUMBER` override the defaults. The xtool check no longer stops the script when xtool is a source build (`xtool commit <sha>`). |
| `.gitignore` | Adds `*.key` and `*.pem`. `*.cer` and `*.mobileprovision` were already there. |

## Facts behind the choices

- `actool` in the xtool SDK is an arm64 Mach-O, so it can't run on Linux. That's why `Assets.car` is compiled on the Mac and committed. Its catalog hash (`a81bd86c…`) matches the repo's `Resources/Assets.xcassets`.
- The owner's SDK says iOS 27.1 (24A94232) and Xcode 27.1 (27A9275), the same as the Mac runner. The values in the owner's request (23C53, `swift.6000…`) belong to an older Xcode, so the script reads the real ones.
- Editing the bundle breaks its signature, and `xtool upload` doesn't sign, which its own docs say. App Store Connect needs a distribution signature, so signing is part of the step. rcodesign is the same code xtool signs with internally. The owner approved installing it on 2026-12-12.
- The owner's App Store profile covers only `dev.projectgo.stride`. Its App Groups list is empty, and it has no NFC or WeatherKit. Until there are profiles for `.widgets` and `.share`, the `.ipa` ships without the extensions. The app's own data lives in Application Support and its settings fall back to local defaults, so leaving out the App Group doesn't lose anything.

## Results

- Unsigned dry run on the owner's PC (`d82087b`, real xtool `.ipa`, real profile, real SDK): exit 0, and `xtool upload --check` printed "No errors found".
- rcodesign 0.29.0 installed on the PC in `~/.local/bin`. That release has no GitHub asset digest, so its SHA-256 (`dbe85ced…600002`) was checked against the release's `.sha256` file, its `SHA256SUMS` and a separate download from the cloud. All matched.
- Signed run on the PC (`d82087b`): `Stride-AppStore.ipa`, 3.2 MB, build `2612121509`. `rcodesign verify` found no problems. The leaf certificate is Apple Distribution with an Apple timestamp, the entitlements are `aps-environment`, `beta-reports-active`, HealthKit, the team and app identifiers, and `get-task-allow` false. `xtool upload --check` printed "No errors found". Not uploaded.
- That run found two rough edges, fixed in the next commit: the certificate was only looked for in the repo folder (now the profiles folder too), and an empty `PlugIns` folder was left once both extensions were out (now removed). 12 tests.

- One-shot test on the owner's PC with `~/run.sh --ipa` at `3a51d1f`, twice in a row: both exit 0, both signed, `xtool upload --check` "No errors found" both times, no `PlugIns` folder left, 3.2 MB, build `2612121538`. The first try stopped at the xtool check because the PC still had the old `run.sh` (with the `xtool commit <sha>` bug), and the checks ran before the pull, so it could never fetch its own fix. One manual `git pull` got past it. `run.sh` now pulls before any check and restarts itself when the pull changed `run.sh` (tested with a scratch repo: a docs-only pull carries on, a `run.sh` change restarts with `--no-pull` and the same options).

## Next

- Upload when the owner asks: `xtool upload xtool/Stride-AppStore.ipa --wait` after `xtool auth login --mode key`.
- For the widget and share extension: assign the App Group to all three App IDs, create App Store profiles for `.widgets` and `.share`, and download them into `~/ProjectGo`.
