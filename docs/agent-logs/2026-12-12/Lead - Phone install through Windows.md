---
type: handoff
date: 2026-12-12
tags: [handoff, stride, xtool, wsl, install]
---

# Phone install: through Apple's service on Windows, without NFC and WeatherKit

**Why:** on 2026-12-12 the owner plugged the iPhone in and asked for the install to be done for them. `~/run.sh` couldn't finish, for two separate reasons. Both are fixed in `run.sh` now.

## What went wrong

1. **The usbipd link drops mid-copy.** The build of `a55802b` was fine, but three installs hung at "Installing to device" (the first for 40 minutes). `dmesg` in Ubuntu showed `vhci_hcd` unlinking URBs with status -104 (connection reset) at each hang, then lockdownd reported mux error -8. Pairing validated and the phone had plenty of space. Windows' Apple Devices helpers (`AppleMobileDeviceLauncher`, `AppleMobileDeviceProcess`) also held the phone ("Device busy") until they were closed, and once grabbed it back after a detach.
2. **iOS refused the signed app.** Once the copy went through Windows, the install failed with `ApplicationVerificationFailed ... 0xe8008015 (A valid provisioning profile for this executable was not found.)`. The app asked for NFC Tag Reading and WeatherKit, but the profile xtool made for its `XTL-` prefixed App ID grants only HealthKit, push, App Groups and the basics. On 2026-12-10 xtool dropped such entitlements when signing; xtool 2 no longer does, so the mismatch only showed now. The two extensions' profiles matched.

## What fixed it on the PC

- `%UserProfile%\.wslconfig` now has `networkingMode=mirrored` under `[wsl2]` (the old file is backed up as `.wslconfig.bak-2026-12-12`). Ubuntu's `127.0.0.1:27015` is then Windows' own, where Apple's usbmuxd listens.
- Apple Devices is open, so its phone service runs.
- `USBMUXD_SOCKET_ADDRESS=127.0.0.1:27015 xtool dev` sees the phone. A socat relay from `/var/run/usbmuxd` to the same port didn't work (`idevice_id` couldn't list devices), so don't bother with it.
- `a55802b` installed with both extensions, signed without NFC and WeatherKit.

## What changed in the repo

| File | Change |
|---|---|
| `run.sh` | `connect_iphone` goes through Apple's service on Windows when `127.0.0.1:27015` answers. With mirrored networking and the port closed, it opens Apple Devices first. It hands a phone attached to WSL back to Windows, sets `USBMUXD_SOCKET_ADDRESS`, and skips usbipd and usbmuxd. `--usbip` keeps the old route. `--all-capabilities` signs with `Stride.entitlements`. Failure hints cover `0xe8008015` and mux errors. The login retry now only fires on xtool's login messages, not on any line with "Signing" in it. |
| `Stride.sideload.entitlements` | New: `Stride.entitlements` without NFC and WeatherKit. `xtool.yml` points at it. |
| `xtool.yml` | `entitlementsPath: Stride.sideload.entitlements`. `run.sh --ipa` still swaps in `Stride.release.entitlements`, now matching any current path. |
| `tools/xtool/check-package.sh` | Checks the sideload file exists, has HealthKit, and adds no key that `Stride.entitlements` lacks. Also checks that `xtool.yml`'s entitlements file exists. |
| `README.md`, `project.yml` comment | The Windows route, mirrored networking, the new options, and how to turn NFC and the forecast on. |

Checked here: `bash -n`, shellcheck 0.10.0 (clean), `check-package.sh` (passes, and fails as it should when the sideload file gains a key). A harness that loads `run.sh`'s functions chose the Windows route with the port open, usbipd with it closed, and usbipd with `--usbip`. It also handed back a phone that a stub `usbipd list` reported as Attached. The Xcode build doesn't use the new file.

CI on `c73cc5e`: run [48983344739](https://github.com/bodhidwyer/project-go-ios/actions/runs/48983344739) passed (109 kit tests, 46 app tests, Watch built, no Swift warnings; the `package` job's shellcheck, package check and xtool build with both extensions passed). `feature/stride-pro` was fast-forwarded to it, closing PR 11.

## Next

- Run `~/run.sh` on the PC once this reaches `feature/stride-pro`, to confirm the script itself installs through Windows.
- NFC and the hourly forecast stay off in phone builds until the owner ticks NFC Tag Reading and WeatherKit on the `XTL-` App ID and runs `~/run.sh --all-capabilities`. The TestFlight build has both.
