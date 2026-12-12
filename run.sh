#!/usr/bin/env bash
#
# Stride: build the app and install it on your iPhone from Ubuntu (WSL).
#
# EVERY TIME
#   1. Plug the iPhone in with a cable and unlock it.
#   2. In Ubuntu, run:   ~/run.sh
#
#   That's it. The script pulls the latest code and reaches the iPhone
#   through Apple's phone service on Windows (the Apple Devices app). Then
#   `xtool dev build` builds the app, tools/xtool/dev_sign.py signs it with
#   your team's development profile and certificate, and ideviceinstaller
#   puts it on the phone. xtool's own install step isn't used, because it
#   always signs again with an XTL- profile of its own. Reaching Windows
#   needs WSL's mirrored networking; without it, the script shares the
#   iPhone with WSL over usbipd and starts usbmuxd instead. If Windows can't
#   be reached from WSL, it prints the PowerShell commands to attach the
#   phone by hand.
#
# THE FIRST RUN ALSO SETS UP (each step is checked and skipped once done)
#   - The Ubuntu libraries Swift needs, and usbmuxd. sudo asks for your
#     Ubuntu password for this.
#   - The iOS SDK. Download Xcode 27.1 as a .xip from
#     https://developer.apple.com/download/all/?q=Xcode into your Windows
#     Downloads folder first; the script finds it there.
#   - Sharing the iPhone with WSL. Windows asks for admin rights once.
#   - ideviceinstaller, which copies the signed app to the phone (sudo).
#   - On the iPhone: tap Trust, and turn on Developer Mode (Settings >
#     Privacy & Security, then restart).
#
# SIGNING FILES (once, from your paid team's developer account)
#   Put these next to this script (README.md, "Signing phone builds"):
#   - The development profile for dev.projectgo.stride, any name ending in
#     .mobileprovision. Profiles for .widgets and .share add the widgets
#     and the share sheet; without them those two are left out.
#   - The Apple Development certificate those profiles were made with (.cer).
#   - Its private key at ~/stride-dev.key (chmod 600).
#   - rcodesign, which signs on Linux (README.md, "App Store from Linux").
#   The team comes from the profiles, so it's never written into the repo.
#
# OPTIONS
#   --release   build in Release mode (faster, no sample-data switch)
#   --ipa       build the App Store .ipa, xtool/Stride-AppStore.ipa. No
#               iPhone needed. xtool's Release build lacks what Xcode adds,
#               so tools/xtool/appstore_ipa.py puts in the compiled icon
#               catalog, Xcode's Info.plist keys and the App Store profile,
#               then signs it with your distribution certificate
#               (README.md, "App Store from Linux").
#   --unsigned  with --ipa: skip signing (App Store Connect rejects that)
#   --allow-missing-capabilities
#               install even if the development profile lacks something
#               Stride.entitlements asks for (NFC, WeatherKit, an App Group).
#               Without this the script stops and names what to turn on.
#   --check     run the checks, then stop before building
#   --no-pull   build the code as it is, without updating it first
#   --usbip     share the iPhone with WSL over usbipd even when Apple's
#               service on Windows can be reached
#   --help      show this text
#
# Full notes: README.md next to this script.

set -euo pipefail

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
PROJECT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
APPLE_VENDOR_ID="05ac"
MIN_SWIFT="6.4"
MIN_XTOOL="1.20.1"
MIN_SDK_MAJOR=27

configuration="debug"
check_only=false
make_ipa=false
ipa_unsigned=false
pull=true
force_usbip=false
allow_missing=false
via_windows=false
device_udid=""

# Apple's phone service on Windows (Apple Devices, or iTunes) listens here.
# With WSL's mirrored networking, 127.0.0.1 in Ubuntu is Windows' own.
WINDOWS_MUX_HOST="127.0.0.1"
WINDOWS_MUX_PORT="27015"

# Kept for restarting with a newer copy of this script (update_code).
script_args=("$@")
for arg in "$@"; do
    case "$arg" in
        --release) configuration="release" ;;
        --check) check_only=true ;;
        --ipa) make_ipa=true; configuration="release" ;;
        --unsigned) ipa_unsigned=true ;;
        --no-pull) pull=false ;;
        --usbip) force_usbip=true ;;
        --allow-missing-capabilities) allow_missing=true ;;
        -h|--help) sed -n '3,/^$/p' "$SCRIPT_PATH" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (try --help)" >&2; exit 2 ;;
    esac
done

# ---------------------------------------------------------------- output ---

if [[ -t 1 ]]; then
    bold=$'\e[1m'; green=$'\e[32m'; yellow=$'\e[33m'; red=$'\e[31m'; reset=$'\e[0m'
else
    bold=""; green=""; yellow=""; red=""; reset=""
fi

step() { printf '\n%s==> %s%s\n' "$bold" "$*" "$reset"; }
ok()   { printf '%s  ok%s  %s\n' "$green" "$reset" "$*"; }
note() { printf '%s  !%s   %s\n' "$yellow" "$reset" "$*"; }
fail() { printf '\n%sStopped:%s %s\n' "$red" "$reset" "$*" >&2; exit 1; }

# True when $1 >= $2 for dotted versions like 6.4.3 and 6.4.
version_at_least() {
    [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" == "$2" ]]
}

is_wsl() {
    [[ -n "${WSL_DISTRO_NAME:-}" ]] || grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null
}

# Windows programs print warnings when started from a Linux folder, so run
# them from C:\.
windows() { (cd /mnt/c 2>/dev/null || true; "$@"); }

# --------------------------------------------------------------- swift ----

swift_libraries() {
    local version_id=""
    # shellcheck disable=SC1091
    [[ -r /etc/os-release ]] && version_id="$(. /etc/os-release && echo "${VERSION_ID:-}")"
    # From https://swift.org/install/linux/tarball/
    case "$version_id" in
        22.04) echo "binutils git gnupg2 libc6-dev libcurl4-openssl-dev libedit2 libgcc-11-dev libpython3-dev libsqlite3-0 libstdc++-11-dev libxml2-dev libz3-dev pkg-config python3-lldb-13 tzdata zip unzip zlib1g-dev" ;;
        26.04) echo "binutils binutils-gold git gnupg2 libc6-dev libcurl4-openssl-dev libedit2 libgcc-15-dev libpython3-dev libsqlite3-0 libstdc++-15-dev libxml2-dev libncurses-dev libz3-dev pkg-config tzdata unzip zip zlib1g-dev" ;;
        *) echo "binutils git gnupg2 libc6-dev libcurl4-openssl-dev libedit2 libgcc-13-dev libncurses-dev libpython3-dev libsqlite3-0 libstdc++-13-dev libxml2-dev libz3-dev pkg-config tzdata zip unzip zlib1g-dev" ;;
    esac
}

check_swift() {
    step "Swift"
    if ! command -v swift >/dev/null 2>&1; then
        local env_file="${SWIFTLY_HOME_DIR:-$HOME/.local/share/swiftly}/env.sh"
        if [[ -r "$env_file" ]]; then
            set +u
            # shellcheck disable=SC1090
            . "$env_file"
            set -u
        fi
    fi
    if ! command -v swift >/dev/null 2>&1; then
        fail "Swift isn't installed. Install it with swiftly, then run this again:
    curl -O https://download.swift.org/swiftly/linux/swiftly-\$(uname -m).tar.gz
    tar zxf swiftly-\$(uname -m).tar.gz && ./swiftly init --quiet-shell-followup
    . ~/.local/share/swiftly/env.sh && swiftly install $MIN_SWIFT"
    fi

    local output
    if ! output="$(swift --version 2>&1)"; then
        note "Swift won't start yet. It needs some Ubuntu libraries."
        note "Installing them with apt (sudo asks for your Ubuntu password):"
        local libraries
        read -r -a libraries <<<"$(swift_libraries)"
        sudo apt-get update -qq
        sudo apt-get install -y -qq "${libraries[@]}"
        output="$(swift --version 2>&1)" || fail "Swift still won't start:
$output"
    fi
    local version
    version="$(grep -oE 'Swift version [0-9]+(\.[0-9]+)+' <<<"$output" | head -n1 | awk '{print $3}')"
    if [[ -n "$version" ]] && ! version_at_least "$version" "$MIN_SWIFT"; then
        note "Swift $version is older than $MIN_SWIFT, which Xcode 27's SDK expects."
        note "Update with: swiftly install $MIN_SWIFT && swiftly use $MIN_SWIFT"
    fi
    ok "Swift ${version:-(version unknown)}"
}

# --------------------------------------------------------------- xtool ----

check_xtool() {
    step "xtool"
    command -v xtool >/dev/null 2>&1 || fail "xtool isn't on your PATH. Install it with:
    curl -fL \"https://github.com/xtool-org/xtool/releases/latest/download/xtool-\$(uname -m).AppImage\" -o /tmp/xtool
    chmod +x /tmp/xtool && sudo mv /tmp/xtool /usr/local/bin/xtool"

    local output version
    if ! output="$(xtool --version 2>&1)"; then
        fail "xtool won't start:
$output
If that mentions FUSE, install it: sudo apt-get install -y libfuse2t64   (Ubuntu 22.04: libfuse2)"
    fi
    # Release builds print a version; builds from source print "xtool commit
    # <sha>" instead. grep finds nothing then, which mustn't stop the script.
    version="$(grep -oE '[0-9]+\.[0-9]+\.[0-9]+' <<<"$output" | head -n1 || true)"
    if [[ -n "$version" ]] && ! version_at_least "$version" "$MIN_XTOOL"; then
        note "xtool $version predates Xcode 27 support ($MIN_XTOOL). Update it with the curl command in README.md."
    fi
    if [[ -n "$version" ]]; then
        ok "xtool $version"
    else
        ok "$(head -n1 <<<"$output")"
    fi
}

windows_downloads() {
    is_wsl || return 1
    local profile
    profile="$(windows cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')" || return 1
    [[ -n "$profile" && "$profile" != *%* ]] || return 1
    wslpath -u "$profile\\Downloads" 2>/dev/null
}

find_xcode_xip() {
    local folders=("$HOME/Downloads" "$HOME")
    local downloads
    if downloads="$(windows_downloads)"; then folders+=("$downloads"); fi
    local folder newest=""
    for folder in "${folders[@]}"; do
        [[ -d "$folder" ]] || continue
        local xip
        for xip in "$folder"/Xcode*.xip; do
            [[ -f "$xip" ]] || continue
            if [[ -z "$newest" || "$xip" -nt "$newest" ]]; then newest="$xip"; fi
        done
    done
    [[ -n "$newest" ]] && printf '%s\n' "$newest"
}

installed_sdk_version() {
    # xtool keeps the SDK as .../iPhoneOS<version>.sdk inside its Swift SDK bundle.
    local sdk
    sdk="$(find "$HOME/.swiftpm" "$HOME/.config" "${XDG_DATA_HOME:-$HOME/.local/share}" -maxdepth 9 \
        -type d -name 'iPhoneOS[0-9]*.sdk' -print -quit 2>/dev/null)"
    [[ -n "$sdk" ]] || return 1
    sdk="${sdk##*/iPhoneOS}"
    printf '%s\n' "${sdk%.sdk}"
}

check_sdk() {
    step "iOS SDK"
    # xtool 2 keeps its SDK in ~/.config/xtool and no longer registers it with
    # `swift sdk list`, so ask xtool (and fall back to SwiftPM for xtool 1).
    # Read the outputs first: with pipefail, `grep -q` closing the pipe early
    # made the check fail and reinstall the SDK on every run.
    local xtool_sdk swift_sdks
    xtool_sdk="$(xtool sdk status 2>/dev/null || true)"
    swift_sdks="$(swift sdk list 2>/dev/null || true)"
    if ! grep -qi 'is installed' <<<"$xtool_sdk" && ! grep -qx 'darwin' <<<"$swift_sdks"; then
        note "The iOS SDK isn't installed yet. It comes from Xcode 27.1's .xip."
        local xip
        xip="${XCODE_XIP:-$(find_xcode_xip || true)}"
        [[ -n "$xip" && -f "$xip" ]] || fail "Couldn't find Xcode's .xip. Download Xcode 27.1 from
    https://developer.apple.com/download/all/?q=Xcode
(it needs your Apple ID) into your Windows Downloads folder, then run this again.
Or point at it: XCODE_XIP=/path/to/Xcode_27.1.xip ~/run.sh"
        local free_gb
        free_gb="$(df -Pk "$HOME" | awk 'NR==2 {print int($4/1048576)}')"
        if (( free_gb < 30 )); then
            note "Only ${free_gb} GB free in your Linux home. Installing the SDK can need about 30 GB."
        fi
        note "Installing from $xip. This takes a while."
        xtool sdk install "$xip"
    fi
    local version
    if version="$(installed_sdk_version)"; then
        if (( ${version%%.*} < MIN_SDK_MAJOR )); then
            fail "The installed SDK is iOS $version, but Stride needs Xcode 27's (iOS $MIN_SDK_MAJOR).
Download Xcode 27.1's .xip, then run: xtool sdk install /path/to/Xcode_27.1.xip"
        fi
        ok "iOS $version SDK"
    else
        ok "Installed (couldn't read its version)"
    fi
}

# -------------------------------------------------------------- iPhone ----

iphone_on_usb() {
    local file
    for file in /sys/bus/usb/devices/*/idVendor; do
        [[ -r "$file" && "$(<"$file")" == "$APPLE_VENDOR_ID" ]] && return 0
    done
    return 1
}

usbipd_command() {
    if command -v usbipd.exe >/dev/null 2>&1; then echo "usbipd.exe"; return 0; fi
    local fallback="/mnt/c/Program Files/usbipd-win/usbipd.exe"
    [[ -x "$fallback" ]] && echo "$fallback"
}

manual_attach_help() {
    cat >&2 <<'EOF'
Attach the iPhone by hand, then run this again:
  1. PowerShell (as administrator):  usbipd list
     Find "Apple Mobile Device USB Composite Device" and note its BUSID.
     First time only, share it:        usbipd bind --busid <BUSID>
  2. PowerShell (normal):            usbipd attach --wsl --busid <BUSID>
EOF
}

attach_iphone() {
    step "iPhone"
    if iphone_on_usb; then
        ok "Attached to WSL"
        return 0
    fi
    if ! is_wsl; then
        fail "No iPhone found on USB. Plug it in, unlock it and run this again."
    fi
    local usbipd
    if ! usbipd="$(usbipd_command)"; then
        manual_attach_help
        fail "Couldn't reach usbipd from WSL."
    fi

    local line busid
    line="$(windows "$usbipd" list 2>/dev/null | tr -d '\r' | grep -E "^[0-9]+-[0-9]+[[:space:]]+${APPLE_VENDOR_ID}:" | head -n1 || true)"
    [[ -n "$line" ]] || fail "Windows doesn't see an iPhone. Plug it in with a data cable, unlock it and run this again."
    busid="$(awk '{print $1}' <<<"$line")"
    [[ "$busid" =~ ^[0-9]+-[0-9]+$ ]] || fail "Couldn't read the iPhone's BUSID from: $line"

    if [[ "$line" == *"Not shared"* ]]; then
        note "Sharing the iPhone (BUSID $busid) with WSL. Windows asks for admin rights once; click Yes."
        windows powershell.exe -NoProfile -Command \
            "Start-Process -FilePath usbipd -ArgumentList 'bind','--busid','$busid' -Verb RunAs -Wait" \
            || { manual_attach_help; fail "Sharing the iPhone didn't work."; }
    fi

    note "Attaching the iPhone (BUSID $busid) to WSL"
    if ! windows "$usbipd" attach --wsl --busid "$busid"; then
        manual_attach_help
        fail "usbipd couldn't attach the iPhone."
    fi
    local waited=0
    until iphone_on_usb; do
        (( waited >= 20 )) && fail "The iPhone was attached but hasn't shown up in WSL. Unplug it, plug it back in and run this again."
        sleep 1
        waited=$(( waited + 1 ))
    done
    ok "Attached to WSL"
}

# usbipd's link can drop halfway through copying the app: xtool hangs at
# "Installing to device" or reports a mux error, and dmesg shows vhci_hcd
# unlinking URBs with -104. Going through Apple's own service on Windows
# avoids the link entirely. xtool's Linux install guide points to the same
# workaround.
windows_mux_open() {
    timeout 2 bash -c "</dev/tcp/$WINDOWS_MUX_HOST/$WINDOWS_MUX_PORT" 2>/dev/null
}

mirrored_networking() {
    command -v wslinfo >/dev/null 2>&1 && [[ "$(wslinfo --networking-mode 2>/dev/null)" == "mirrored" ]]
}

# Apple Devices starts its phone service when it opens. iTunes runs it as a
# Windows service, so it's usually up already.
start_apple_devices() {
    note "Opening Apple Devices on Windows so its phone service starts"
    # shellcheck disable=SC2016
    windows powershell.exe -NoProfile -Command \
        '$app = Get-StartApps | Where-Object { $_.Name -like "*Apple Devices*" } | Select-Object -First 1; if ($app) { Start-Process ("shell:AppsFolder\" + $app.AppID) } else { exit 1 }' \
        >/dev/null 2>&1 || return 1
    local waited=0
    until windows_mux_open; do
        (( waited >= 20 )) && return 1
        sleep 1
        waited=$(( waited + 1 ))
    done
}

# An iPhone attached to WSL is hidden from Windows, so hand it back.
release_usbip_attachment() {
    local usbipd line busid
    usbipd="$(usbipd_command)" || return 0
    line="$(windows "$usbipd" list 2>/dev/null | tr -d '\r' | grep -E "^[0-9]+-[0-9]+[[:space:]]+${APPLE_VENDOR_ID}:" | head -n1 || true)"
    [[ "$line" == *Attached* ]] || return 0
    busid="$(awk '{print $1}' <<<"$line")"
    note "Handing the iPhone (BUSID $busid) back to Windows"
    windows "$usbipd" detach --busid "$busid" >/dev/null 2>&1 \
        || note "Couldn't detach it. If xtool can't see the phone, run in PowerShell: usbipd detach --busid $busid"
    sleep 3
}

# Picks how to reach the iPhone: Apple's service on Windows when Ubuntu can
# reach it, otherwise usbipd and usbmuxd inside Ubuntu.
connect_iphone() {
    if ! $force_usbip && is_wsl; then
        if windows_mux_open || { mirrored_networking && start_apple_devices; }; then
            step "iPhone"
            release_usbip_attachment
            export USBMUXD_SOCKET_ADDRESS="$WINDOWS_MUX_HOST:$WINDOWS_MUX_PORT"
            via_windows=true
            ok "Through Apple's phone service on Windows ($USBMUXD_SOCKET_ADDRESS)"
            return 0
        fi
        if mirrored_networking; then
            note "Apple's phone service on Windows isn't answering. Open Apple Devices (or iTunes) to use it; trying usbipd for now."
        fi
    fi
    attach_iphone
    start_usbmuxd
}

start_usbmuxd() {
    step "usbmuxd"
    if ! command -v usbmuxd >/dev/null 2>&1; then
        note "Installing usbmuxd, which lets Linux talk to the iPhone (sudo asks for your password)."
        sudo apt-get update -qq
        sudo apt-get install -y -qq usbmuxd
    fi
    if ! pgrep -x usbmuxd >/dev/null 2>&1; then
        note "Starting usbmuxd (sudo may ask for your password)."
        sudo systemctl start usbmuxd 2>/dev/null || sudo usbmuxd
        sleep 1
    fi
    pgrep -x usbmuxd >/dev/null 2>&1 || fail "usbmuxd didn't start. Try: sudo usbmuxd -f -v   and read what it says."
    ok "Running"
}

# Waits until xtool can see the phone through usbmuxd.
find_device() {
    local listing
    listing="$(timeout 30 xtool devices 2>/dev/null || true)"
    grep -E '\]: [0-9A-Fa-f-]{20,}$' <<<"$listing" | head -n1
}

check_device_visible() {
    note "If the iPhone asks \"Trust This Computer?\", tap Trust and enter your passcode."
    local device
    device="$(find_device)"
    if [[ -z "$device" ]] && $via_windows; then
        note "xtool can't see the iPhone yet. Waiting a few seconds for Windows to pick it up."
        sleep 5
        device="$(find_device)"
        [[ -n "$device" ]] || fail "xtool can't see the iPhone through Apple's service on Windows. Unlock it, tap Trust if it asks, check Apple Devices shows it, then run this again. (~/run.sh --usbip tries usbipd instead.)"
    fi
    if [[ -z "$device" ]]; then
        note "xtool can't see the iPhone yet. Restarting usbmuxd once."
        sudo usbmuxd -X >/dev/null 2>&1 || true
        sleep 1
        sudo systemctl restart usbmuxd 2>/dev/null || sudo usbmuxd
        sleep 2
        device="$(find_device)"
    fi
    [[ -n "$device" ]] || fail "xtool still can't see the iPhone. Unlock it, tap Trust if it asks, try another cable or USB port, then run this again."
    ok "$device"
    # dev_sign.py checks the profile lists this phone, and ideviceinstaller
    # installs to it.
    device_udid="$(grep -oE '[0-9A-Fa-f-]{20,}$' <<<"$device" || true)"
}

# ---------------------------------------------------------------- code ----

update_code() {
    step "Code"
    if ! $pull || [[ ! -d "$PROJECT_DIR/.git" ]]; then
        ok "Building what's in $PROJECT_DIR"
        return 0
    fi
    if [[ -n "$(git -C "$PROJECT_DIR" status --porcelain --untracked-files=no)" ]]; then
        note "You have local changes, so I'm not pulling. Building what's here."
        return 0
    fi
    local before
    before="$(git -C "$PROJECT_DIR" rev-parse HEAD)"
    if git -C "$PROJECT_DIR" pull --ff-only --quiet; then
        ok "Up to date at $(git -C "$PROJECT_DIR" log -1 --format='%h %s')"
    else
        note "Couldn't update (offline?). Building what's here."
        return 0
    fi
    # The new run.sh may fix the very checks that follow, so carry on with it.
    if ! git -C "$PROJECT_DIR" diff --quiet "$before" HEAD -- run.sh; then
        note "run.sh itself was updated, so restarting with the new one"
        exec bash "$SCRIPT_PATH" --no-pull "${script_args[@]}"
    fi
}

# ------------------------------------------------------------- signing ----

# Signing files, checked before the long build. dev_sign.py checks what's
# inside them (team, devices, certificate, capabilities). Every location can
# be moved with these variables:
#   STRIDE_PROFILES_DIR  folder with the .mobileprovision files (default: here)
#   STRIDE_DEV_CERT      Apple Development .cer (default: the .cer the
#                        profile lists, found here)
#   STRIDE_DEV_KEY       its private key, PEM (default: ~/stride-dev.key)
#   STRIDE_TEAM_ID       optional; the profiles must belong to this team
check_signing() {
    step "Signing files"
    local profiles_dir="${STRIDE_PROFILES_DIR:-$PROJECT_DIR}"
    local key="${STRIDE_DEV_KEY:-$HOME/stride-dev.key}"
    compgen -G "$profiles_dir/*.mobileprovision" >/dev/null \
        || fail "No provisioning profile in $profiles_dir. Download the development profile for dev.projectgo.stride from developer.apple.com (Certificates, Identifiers & Profiles > Profiles) and save it there. README.md, \"Signing phone builds\"."
    [[ -f "$key" ]] || fail "No private key at $key. It's the key your Apple Development certificate was made from (README.md, \"Signing phone builds\"). Put it there, or set STRIDE_DEV_KEY."
    if ! command -v rcodesign >/dev/null 2>&1 && [[ ! -x "$HOME/.local/bin/rcodesign" ]]; then
        fail "rcodesign isn't installed. It signs the app on Linux; README.md (\"App Store from Linux\") shows how to install and check it."
    fi
    command -v python3 >/dev/null 2>&1 || fail "Signing needs python3: sudo apt-get install -y python3"
    ok "Profiles in $profiles_dir, key $key"
}

# Copies a signed .ipa to the phone without signing it again, unlike
# `xtool install`. Uses the same usbmuxd as xtool, including Apple's service
# on Windows through USBMUXD_SOCKET_ADDRESS.
check_ideviceinstaller() {
    if ! command -v ideviceinstaller >/dev/null 2>&1; then
        note "Installing ideviceinstaller, which copies the signed app to the iPhone (sudo asks for your password)."
        sudo apt-get update -qq
        sudo apt-get install -y -qq ideviceinstaller
    fi
    command -v ideviceinstaller >/dev/null 2>&1 || fail "ideviceinstaller didn't install. Try: sudo apt-get install ideviceinstaller"
}

# $2 collects ideviceinstaller's output for explain_failure.
install_on_iphone() {
    local ipa="$1" log="$2" status=0
    check_ideviceinstaller
    local target=()
    [[ -n "$device_udid" ]] && target=(-u "$device_udid")
    # Version 1.2 has commands ("install PATH"); older ones take -i PATH.
    if ideviceinstaller --help 2>&1 | grep -qE -- '-i, --install'; then
        ideviceinstaller "${target[@]}" -i "$ipa" 2>&1 | tee "$log" || status=$?
    else
        ideviceinstaller "${target[@]}" install "$ipa" 2>&1 | tee "$log" || status=$?
    fi
    # Some versions print an error and still exit 0.
    [[ "$status" -eq 0 ]] && ! grep -qE '^ERROR' "$log"
}

build_and_install() {
    step "Building Stride ($configuration)"
    note "Keep the iPhone unlocked. If it asks \"Trust This Computer?\", tap Trust."
    cd "$PROJECT_DIR"
    local build=(xtool dev build)
    if [[ "$configuration" == "release" ]]; then
        build+=(--configuration release)
        expose_llvm_tools
    fi
    rm -rf "$PROJECT_DIR/xtool/Stride.app"
    "${build[@]}" || fail "The build failed. Send the error above to Claude."
    [[ -d "$PROJECT_DIR/xtool/Stride.app" ]] || fail "xtool didn't write xtool/Stride.app. Send the output above to Claude."

    step "Signing with your development profile"
    local ipa="$PROJECT_DIR/xtool/Stride-Dev.ipa"
    local args=(--app "$PROJECT_DIR/xtool/Stride.app" --out "$ipa")
    [[ -n "$device_udid" ]] && args+=(--udid "$device_udid")
    [[ -n "${STRIDE_PROFILES_DIR:-}" ]] && args+=(--profiles "$STRIDE_PROFILES_DIR")
    [[ -n "${STRIDE_DEV_CERT:-}" ]] && args+=(--cert "$STRIDE_DEV_CERT")
    [[ -n "${STRIDE_DEV_KEY:-}" ]] && args+=(--key "$STRIDE_DEV_KEY")
    $allow_missing && args+=(--allow-missing)
    python3 "$PROJECT_DIR/tools/xtool/dev_sign.py" "${args[@]}" \
        || fail "The app isn't signed. The lines above say what's missing."

    step "Installing on the iPhone"
    local log
    log="$(mktemp -t stride-install.XXXXXX)"
    if install_on_iphone "$ipa" "$log"; then
        rm -f "$log"
        return 0
    fi
    explain_failure "$log"
    rm -f "$log"
    exit 1
}

explain_failure() {
    local log="$1"
    printf '\n%sThe install failed.%s Common fixes:\n' "$red" "$reset" >&2
    if grep -qiE '0xe8008015|0xe800801c|valid provisioning profile|ApplicationVerificationFailed' "$log"; then
        echo "  - iOS refused the app's signature or profile. Check the iPhone is in the development profile (Devices in the developer portal), then download the profile again." >&2
    fi
    if grep -qiE 'mux ?error|muxError|No device found|Could not connect' "$log" && ! $via_windows; then
        echo "  - The USB link to WSL dropped. Turn on WSL's mirrored networking and open Apple Devices, and run.sh will go through Apple's service on Windows instead (README.md > Put it on your iPhone)." >&2
    fi
    if grep -qiE 'developer ?mode|DeveloperModeNotEnabled' "$log"; then
        echo "  - Turn on Developer Mode: Settings > Privacy & Security > Developer Mode, then restart the iPhone." >&2
    fi
    if grep -qiE 'PasswordProtected|locked' "$log"; then
        echo "  - Unlock the iPhone and keep it unlocked until the install finishes." >&2
    fi
    echo "  - Keep the phone unlocked and plugged in, then run ~/run.sh again." >&2
    echo "  - Still stuck? Send the error above to Claude." >&2
}

# ---------------------------------------------------------------- ipa -----

# xtool's release strip step calls llvm-objcopy, which the Swift toolchain
# ships but swiftly doesn't put on PATH.
expose_llvm_tools() {
    local location bin tools="$HOME/.local/share/stride-tools"
    location="$(swiftly use --print-location 2>/dev/null || true)"
    bin="$location/usr/bin"
    [[ -x "$bin/llvm-objcopy" ]] || return 0
    mkdir -p "$tools"
    rm -f "$tools/llvm-objcopy" "$tools/llvm-strip"
    # llvm-objcopy (run as strip) crashes on the extensions' binaries in
    # xtool 2.0's Release build. This wrapper strips when it can and
    # otherwise keeps the binary unstripped (only a little bigger) instead of
    # failing the whole build.
    local wrapper
    for wrapper in llvm-objcopy llvm-strip; do
        cat > "$tools/$wrapper" <<EOF
#!/usr/bin/env bash
if (exec -a strip "$bin/llvm-objcopy" "\$@") 2>/dev/null; then exit 0; fi
input="" output="" previous=""
for arg in "\$@"; do
    if [[ "\$previous" == "-o" ]]; then output="\$arg"
    elif [[ "\$arg" != -* && -z "\$input" ]]; then input="\$arg"; fi
    previous="\$arg"
done
[[ -n "\$input" ]] || exit 1
[[ -z "\$output" || "\$output" == "\$input" ]] && exit 0
cp -f "\$input" "\$output"
EOF
        chmod +x "$tools/$wrapper"
    done
    export PATH="$tools:$PATH"
}

# Release .ipa with aps-environment = production. xtool.yml is swapped for
# the build and put back afterwards, even if the build fails.
build_ipa() {
    step "Building Stride.ipa (release)"
    cd "$PROJECT_DIR"
    expose_llvm_tools
    cp xtool.yml xtool.yml.run-backup
    trap 'mv -f "$PROJECT_DIR/xtool.yml.run-backup" "$PROJECT_DIR/xtool.yml"' EXIT
    sed -i 's|^entitlementsPath: .*|entitlementsPath: Stride.release.entitlements|' xtool.yml
    local log
    log="$(mktemp -t stride-ipa.XXXXXX)"
    if xtool dev build --configuration release --ipa 2>&1 | tee "$log"; then
        ok "Wrote $PROJECT_DIR/xtool/Stride.ipa"
    elif grep -q 'appex.*strip\|strip.*appex' "$log"; then
        # Known xtool 2.0 beta issue: llvm-objcopy crashes stripping app
        # extensions in Release. Build the app alone so there's still an ipa.
        note "xtool couldn't strip the widget and share extensions (an xtool beta bug)."
        note "Building Stride.ipa without them. Use the Mac build (project.yml) for a full App Store upload."
        python3 - <<'EOF'
s = open("xtool.yml").read()
open("xtool.yml", "w").write(s.split("extensions:")[0])
EOF
        xtool dev build --configuration release --ipa || fail "The release build failed. Send the error above to Claude."
        ok "Wrote $PROJECT_DIR/xtool/Stride.ipa (app only, no extensions)"
    else
        rm -f "$log"
        fail "The release build failed. Send the error above to Claude."
    fi
    rm -f "$log"
    # The App Store step reads xtool.yml, so put it back first.
    mv -f xtool.yml.run-backup xtool.yml
    trap - EXIT
    appstore_ipa
}

# xtool's .ipa can't go to App Store Connect as it is: it has no compiled
# icon catalog, no Xcode keys, no App Store profile and a development
# signature. appstore_ipa.py fixes all four. Everything it reads can be
# moved with these variables:
#   STRIDE_DIST_CERT     Apple Distribution .cer (default: the one *.cer here)
#   STRIDE_DIST_KEY      its private key, PEM (default: ~/stride-dist.key)
#   STRIDE_PROFILES_DIR  folder with the App Store .mobileprovision files
#                        (default: this folder)
#   STRIDE_BUILD_NUMBER  CFBundleVersion (default: UTC time as yymmddHHMM,
#                        so every build can be uploaded)
appstore_ipa() {
    step "App Store .ipa"
    command -v python3 >/dev/null 2>&1 || fail "The App Store step needs python3: sudo apt-get install -y python3"
    local args=(--ipa "$PROJECT_DIR/xtool/Stride.ipa" --out "$PROJECT_DIR/xtool/Stride-AppStore.ipa")
    [[ -n "${STRIDE_DIST_CERT:-}" ]] && args+=(--cert "$STRIDE_DIST_CERT")
    [[ -n "${STRIDE_DIST_KEY:-}" ]] && args+=(--key "$STRIDE_DIST_KEY")
    [[ -n "${STRIDE_PROFILES_DIR:-}" ]] && args+=(--profiles "$STRIDE_PROFILES_DIR")
    args+=(--build-number "${STRIDE_BUILD_NUMBER:-$(date -u +%y%m%d%H%M)}")
    $ipa_unsigned && args+=(--unsigned)
    python3 "$PROJECT_DIR/tools/xtool/appstore_ipa.py" "${args[@]}" \
        || fail "The App Store .ipa isn't ready. The lines above say what's missing."
}

# ---------------------------------------------------------------- main ----

printf '%sStride -> iPhone%s  (%s)\n' "$bold" "$reset" "$PROJECT_DIR"
# Update first: a fix to any check below arrives with the update.
update_code
check_swift
check_xtool
check_sdk

if $make_ipa; then
    build_ipa
    exit 0
fi

check_signing
connect_iphone
check_device_visible

if $check_only; then
    printf '\n%sAll checks passed.%s Run ~/run.sh without --check to build and install.\n' "$green" "$reset"
    exit 0
fi

build_and_install
printf '\n%sDone.%s Stride is on your iPhone. Open it from the Home Screen.\n' "$green" "$reset"
