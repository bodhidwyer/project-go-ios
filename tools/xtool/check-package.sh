#!/usr/bin/env bash
# Fails if the Swift package uses something xtool can't build on Linux.
#
# xtool compiles with the open-source Swift toolchain. It has the
# Observation macros but not Apple's own macro plugins (SwiftData's @Model,
# and on older xtool versions SwiftUI's #Preview and @Entry), and it can't
# compile asset catalogs, storyboards or string catalogs. A Mac build would
# accept all of these, so CI runs this first.
set -euo pipefail
cd "$(dirname "$0")/../.."

status=0
problem() { echo "::error::$*"; status=1; }

# No \b: the Mac runner's BSD grep doesn't support it.
macros='(#Preview|@Previewable|@Entry|@Model|@Transient|@Animatable|@Generable|#Playground)([^A-Za-z0-9_]|$)|@Attribute\(|@Relationship\(|#Index<|#Unique<|@Guide\(|^import SwiftData'
if matches="$(grep -rnE "$macros" Sources Packages/ProjectGoKit/Sources --include='*.swift')"; then
    problem "Apple-only macros or SwiftData in the package (xtool on Linux can't expand them):"
    echo "$matches"
fi

if found="$(find Sources Packages/ProjectGoKit/Sources \( -name '*.xcassets' -o -name '*.storyboard' -o -name '*.xib' -o -name '*.xcstrings' -o -name '*.intentdefinition' \) -print)" && [[ -n "$found" ]]; then
    problem "Xcode-only resources inside the package (xtool can't compile them):"
    echo "$found"
fi

for file in Package.swift xtool.yml Info.plist Stride.entitlements run.sh tools/xtool/dev_sign.py; do
    [[ -f "$file" ]] || problem "Missing $file"
done
entitlements="$(sed -n 's/^entitlementsPath:[[:space:]]*//p' xtool.yml)"
[[ -n "$entitlements" && -f "$entitlements" ]] || problem "xtool.yml entitlementsPath '$entitlements' doesn't exist"
# Phone builds and the Xcode build ask for the same capabilities.
[[ "$entitlements" == "Stride.entitlements" ]] || problem "xtool.yml entitlementsPath is '$entitlements'; phone builds sign with Stride.entitlements"
icon="$(sed -n 's/^iconPath:[[:space:]]*//p' xtool.yml)"
[[ -n "$icon" && -f "$icon" ]] || problem "xtool.yml iconPath '$icon' doesn't exist"
grep -q 'NSHealthShareUsageDescription' Info.plist || problem "Info.plist lacks NSHealthShareUsageDescription"
grep -q 'NSHealthUpdateUsageDescription' Info.plist || problem "Info.plist lacks NSHealthUpdateUsageDescription"
grep -q "com.apple.developer.healthkit" Stride.entitlements || problem "Stride.entitlements lacks HealthKit"
if git ls-files | grep -qE '\.(xcodeproj|xcworkspace)/'; then
    problem "An .xcodeproj or .xcworkspace is checked in; the package must stand alone"
fi

[[ $status == 0 ]] && echo "Package layout is xtool-friendly."
exit $status
