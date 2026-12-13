#!/usr/bin/env python3
"""Turn xtool's release .ipa into one App Store Connect accepts.

xtool builds on Linux, so its .ipa lacks what Xcode adds when it archives
for the App Store. This script adds those pieces, then signs and zips the
result. Steps:

  1. Copy in Assets.car and the loose app icons, and set CFBundleIcons and
     CFBundleIconName. actool only runs on macOS, so ios.yml's
     appstore-assets job compiles these on a Mac. They're kept in
     Resources/AppStore/.
  2. Add the Info.plist keys Xcode stamps (DTXcode, DTSDKBuild and the
     rest). They're read from the SDK xtool built with, falling back to
     Resources/AppStore/Info-AppStore.plist.
  3. Copy embedded.mobileprovision into the app and into every extension
     that has an App Store profile. Extensions without one are left out.
  4. Work out each bundle's entitlements: what the repo asks for, limited
     to what its profile grants, plus the identifiers from the profile.
  5. Sign with the distribution certificate through rcodesign, then zip a
     new .ipa.

run.sh --ipa calls this script. The input .ipa is never changed.
Standard library only.
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import hashlib
import json
import os
import plistlib
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile
from dataclasses import dataclass
from pathlib import Path

# Keys Xcode writes into every bundle's Info.plist, and that xtool upload's
# pre-check and App Store Connect look for.
XCODE_KEYS = [
    "BuildMachineOSBuild",
    "DTCompiler",
    "DTPlatformBuild",
    "DTPlatformName",
    "DTPlatformVersion",
    "DTSDKBuild",
    "DTSDKName",
    "DTXcode",
    "DTXcodeBuild",
]

# Set from the profile, never copied from the repo's entitlements files.
PROFILE_OWNED = {
    "application-identifier",
    "com.apple.developer.team-identifier",
    "get-task-allow",
    "beta-reports-active",
    "keychain-access-groups",
}

IS_TTY = sys.stdout.isatty()


def _paint(code: str, text: str) -> str:
    return f"\033[{code}m{text}\033[0m" if IS_TTY else text


def step(message: str) -> None:
    print(f"\n{_paint('1', '==> ' + message)}")


def ok(message: str) -> None:
    print(f"{_paint('32', '  ok')}  {message}")


def note(message: str) -> None:
    print(f"{_paint('33', '  !')}   {message}")


class Stop(Exception):
    """A problem the person has to fix; printed without a traceback."""


# ------------------------------------------------------------------ zip ----


def extract_ipa(ipa: Path, dest: Path) -> None:
    """Unzip, keeping file modes (the executables need +x) and refusing any
    member or symlink that would land outside dest."""
    root = dest.resolve()
    with zipfile.ZipFile(ipa) as archive:
        for info in archive.infolist():
            target = (dest / info.filename).resolve()
            if target != root and root not in target.parents:
                raise Stop(f"{ipa.name} has a member outside the archive root: {info.filename}")
            mode = info.external_attr >> 16
            if info.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            if stat.S_ISLNK(mode):
                link = archive.read(info).decode()
                if os.path.isabs(link) or not (target.parent / link).resolve().is_relative_to(root):
                    raise Stop(f"{ipa.name} has a symlink pointing outside the app: {info.filename} -> {link}")
                os.symlink(link, target)
                continue
            with archive.open(info) as source, open(target, "wb") as out:
                shutil.copyfileobj(source, out)
            if mode & 0o777:
                os.chmod(target, mode & 0o777)


def make_ipa(root: Path, out: Path) -> None:
    """Zip root/Payload into out, keeping modes and symlinks, in a stable order."""
    partial = out.with_name(out.name + ".partial")
    with zipfile.ZipFile(partial, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for dirpath, dirnames, filenames in os.walk(root / "Payload"):
            dirnames.sort()
            here = Path(dirpath)
            relative = here.relative_to(root).as_posix()
            entry = zipfile.ZipInfo(relative + "/")
            entry.create_system = 3
            entry.external_attr = ((stat.S_IFDIR | 0o755) << 16) | 0x10
            archive.writestr(entry, b"")
            for name in sorted(filenames + [d for d in dirnames if (here / d).is_symlink()]):
                path = here / name
                member = f"{relative}/{name}"
                if path.is_symlink():
                    link = zipfile.ZipInfo(member)
                    link.create_system = 3
                    link.external_attr = (stat.S_IFLNK | 0o755) << 16
                    archive.writestr(link, os.readlink(path))
                else:
                    archive.write(path, member)
            dirnames[:] = [d for d in dirnames if not (here / d).is_symlink()]
    os.replace(partial, out)


# --------------------------------------------------------------- plists ----


def read_plist(path: Path) -> tuple[dict, plistlib.PlistFormat]:
    data = path.read_bytes()
    fmt = plistlib.FMT_BINARY if data.startswith(b"bplist00") else plistlib.FMT_XML
    return plistlib.loads(data), fmt


def write_plist(path: Path, value: dict, fmt: plistlib.PlistFormat = plistlib.FMT_XML) -> None:
    with open(path, "wb") as out:
        plistlib.dump(value, out, fmt=fmt, sort_keys=True)


# ------------------------------------------------------------- profiles ----


@dataclass
class Profile:
    path: Path
    name: str
    team: str
    app_id: str  # the bundle ID part of application-identifier, may end in *
    entitlements: dict
    certificates: list[bytes]
    expires: dt.datetime | None

    def matches(self, bundle_id: str) -> bool:
        if self.app_id.endswith("*"):
            return bundle_id.startswith(self.app_id[:-1])
        return self.app_id == bundle_id


def read_profile(path: Path) -> dict | None:
    """A .mobileprovision is a CMS envelope around an unencrypted XML plist."""
    data = path.read_bytes()
    start = data.find(b"<?xml")
    end = data.find(b"</plist>", start)
    if start < 0 or end < 0:
        return None
    try:
        return plistlib.loads(data[start : end + len(b"</plist>")])
    except Exception:
        return None


def app_store_profiles(folders: list[Path]) -> list[Profile]:
    found: list[Profile] = []
    seen: set[Path] = set()
    now = dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)
    for folder in folders:
        for path in sorted(folder.glob("*.mobileprovision")):
            if path.resolve() in seen:
                continue
            seen.add(path.resolve())
            plist = read_profile(path)
            if plist is None:
                note(f"Skipping {path.name}: not a readable provisioning profile")
                continue
            entitlements = plist.get("Entitlements") or {}
            kind_problem = None
            if plist.get("ProvisionedDevices") is not None or plist.get("ProvisionsAllDevices"):
                kind_problem = "a development, ad hoc or enterprise profile"
            elif entitlements.get("get-task-allow") is True:
                kind_problem = "a development profile (it grants get-task-allow)"
            if kind_problem:
                note(f"Skipping {path.name}: {kind_problem}, not App Store")
                continue
            expires = plist.get("ExpirationDate")
            if isinstance(expires, dt.datetime) and expires < now:
                note(f"Skipping {path.name}: it expired on {expires:%Y-%m-%d}")
                continue
            team, _, app_id = str(entitlements.get("application-identifier", "")).partition(".")
            if not team or not app_id:
                note(f"Skipping {path.name}: it has no application-identifier")
                continue
            found.append(
                Profile(
                    path=path,
                    name=str(plist.get("Name", path.stem)),
                    team=team,
                    app_id=app_id,
                    entitlements=entitlements,
                    certificates=[bytes(c) for c in plist.get("DeveloperCertificates", [])],
                    expires=expires if isinstance(expires, dt.datetime) else None,
                )
            )
    return found


def pick_profile(profiles: list[Profile], bundle_id: str) -> Profile | None:
    exact = [p for p in profiles if p.app_id == bundle_id]
    wildcard = sorted((p for p in profiles if p.app_id.endswith("*") and p.matches(bundle_id)),
                      key=lambda p: -len(p.app_id))
    candidates = exact + wildcard
    if not candidates:
        return None
    # The newest expiry wins when two profiles fit, e.g. after a renewal.
    candidates.sort(key=lambda p: (p.app_id == bundle_id, p.expires or dt.datetime.min), reverse=True)
    return candidates[0]


# --------------------------------------------------------- entitlements ----


def signing_entitlements(requested: dict, profile: Profile, bundle_id: str) -> tuple[dict, list[str]]:
    """Requested entitlements limited to what the profile grants, plus the
    identifiers Xcode takes from the profile. Returns (entitlements, dropped).
    dev_sign.py uses this too, with development profiles."""
    granted = profile.entitlements
    result: dict = {}
    dropped: list[str] = []
    for key, value in requested.items():
        if key in PROFILE_OWNED:
            continue
        if key not in granted:
            # An empty list asks for nothing, so there's nothing to lose.
            if value != []:
                dropped.append(key)
            continue
        allowed = granted[key]
        if isinstance(value, list):
            if isinstance(allowed, list) and not any(str(a).endswith("*") for a in allowed):
                kept = [v for v in value if v in allowed]
                if value and not kept:
                    dropped.append(key)
                    continue
                if len(kept) < len(value):
                    dropped.append(f"{key} ({', '.join(str(v) for v in value if v not in kept)})")
                result[key] = kept
            else:
                result[key] = value
        elif key == "aps-environment" and isinstance(allowed, str):
            # App Store profiles grant "production"; Xcode signs with that.
            result[key] = allowed
        elif isinstance(value, bool):
            if allowed is True or allowed == value:
                result[key] = value
            else:
                dropped.append(key)
        else:
            result[key] = value
    result["application-identifier"] = f"{profile.team}.{bundle_id}"
    result["com.apple.developer.team-identifier"] = profile.team
    if granted.get("beta-reports-active") is True:
        result["beta-reports-active"] = True
    # False for App Store profiles. Development profiles grant True, which
    # lets a debugger attach, as in Xcode's Debug builds.
    result["get-task-allow"] = granted.get("get-task-allow") is True
    return result, dropped


# -------------------------------------------------------------- signing ----


def certificate_der(cert: Path) -> bytes:
    """The certificate as DER, whether the file is DER (.cer) or PEM."""
    data = cert.read_bytes()
    if data.startswith(b"-----BEGIN"):
        body = re.search(rb"-----BEGIN CERTIFICATE-----(.+?)-----END CERTIFICATE-----", data, re.S)
        return base64.b64decode(b"".join(body.group(1).split())) if body else b""
    return data


def nested_code(bundle: Path) -> list[Path]:
    """Frameworks and dylibs inside a bundle, which need their own signature
    before the bundle around them is signed."""
    frameworks = bundle / "Frameworks"
    if not frameworks.is_dir():
        return []
    return sorted(p for p in frameworks.iterdir() if p.suffix in (".framework", ".dylib"))


def sign_bundles(signer: str, key: Path, cert: Path, bundles: list[Path], entitlement_files: dict[Path, Path]) -> None:
    """Sign with rcodesign, inside out: each bundle's frameworks, the
    extensions, then the app. Each outer pass excludes what's already signed
    inside it. bundles[0] is the app."""
    identity = ["--pem-file", str(key)]
    identity += (["--pem-file", str(cert)] if cert.read_bytes().startswith(b"-----BEGIN")
                 else ["--certificate-der-file", str(cert)])

    def sign(path: Path, extra: list[str]) -> None:
        result = subprocess.run([signer, "sign", *identity, *extra, str(path)], capture_output=True, text=True)
        if result.returncode != 0:
            sys.stderr.write(result.stdout + result.stderr)
            raise Stop(f"rcodesign couldn't sign {path.name}")

    app = bundles[0]
    for bundle in bundles[1:] + [app]:
        for code in nested_code(bundle):
            sign(code, ["--exclude", "**"] if code.is_dir() else [])
            ok(f"Signed {bundle.name}/Frameworks/{code.name}")
        extra = ["--entitlements-xml-file", str(entitlement_files[bundle])]
        if bundle == app or nested_code(bundle):
            extra += ["--exclude", "**"]
        sign(bundle, extra)
        ok(f"Signed {bundle.name}")


# ------------------------------------------------------------- xtool.yml ----


def bundle_entitlements(xtool_yml: Path, project: Path, app_entitlements: Path) -> dict[str, Path]:
    """Bundle ID to entitlements file, from xtool.yml. The app's own entry is
    replaced by app_entitlements (the App Store copy)."""
    mapping: dict[str, Path] = {}
    app_id = None
    current_extension: dict[str, str] | None = None
    extensions: list[dict[str, str]] = []
    in_extensions = False
    for raw in xtool_yml.read_text().splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        if not line.startswith(" ") and not line.startswith("-"):
            in_extensions = line.startswith("extensions:")
            key, _, value = line.partition(":")
            if key == "bundleID":
                app_id = value.strip()
            continue
        if not in_extensions:
            continue
        item = line.strip()
        if item.startswith("- "):
            current_extension = {}
            extensions.append(current_extension)
            item = item[2:]
        key, _, value = item.partition(":")
        if current_extension is not None and key.strip() in ("bundleID", "entitlementsPath"):
            current_extension[key.strip()] = value.strip()
    if not app_id:
        raise Stop(f"Couldn't read bundleID from {xtool_yml}")
    mapping[app_id] = app_entitlements
    for extension in extensions:
        if "bundleID" in extension and "entitlementsPath" in extension:
            mapping[extension["bundleID"]] = project / extension["entitlementsPath"]
    return mapping


# ------------------------------------------------------------ Xcode keys ----


def catalog_hash(catalog: Path) -> str:
    """Same recipe as the appstore-assets job: sha256 of the sorted
    `shasum -a 256` listing of every file, paths relative to the parent."""
    base = catalog.parent
    files = sorted((p for p in catalog.rglob("*") if p.is_file()),
                   key=lambda p: p.relative_to(base).as_posix().encode())
    listing = "".join(
        f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(base).as_posix()}\n" for p in files
    )
    return hashlib.sha256(listing.encode()).hexdigest()


def xcode_version_key(version: str) -> str:
    """27.1 -> 2710, 16.2.1 -> 1621, the way Xcode writes DTXcode."""
    parts = [int(p) for p in re.findall(r"\d+", version)[:3]] + [0, 0]
    return f"{parts[0]:02d}{min(parts[1], 9)}{min(parts[2], 9)}"


def sdk_stamp(sdk_root: Path) -> dict[str, str]:
    """The DT* keys that describe the SDK xtool compiled against. Only the
    usual layouts are tried: a recursive search of a 30 GB SDK is too slow."""
    platform = "Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS*.sdk"
    sdks: list[Path] = []
    for pattern in (f"*/Contents/Developer/{platform}", f"Developer/{platform}", platform):
        sdks += sorted(sdk_root.glob(pattern))
    if not sdks:
        return {}
    sdk = next((s for s in sdks if s.name == "iPhoneOS.sdk"), sdks[-1])
    stamp: dict[str, str] = {"DTPlatformName": "iphoneos"}
    try:
        settings = json.loads((sdk / "SDKSettings.json").read_text())
        stamp["DTPlatformVersion"] = str(settings["Version"])
        stamp["DTSDKName"] = str(settings["CanonicalName"])
    except (OSError, KeyError, ValueError):
        return {}
    try:
        build = read_plist(sdk / "System/Library/CoreServices/SystemVersion.plist")[0]["ProductBuildVersion"]
        stamp["DTSDKBuild"] = str(build)
    except (OSError, KeyError, ValueError):
        pass
    for parent in sdk.parents:
        version_plist = parent / "version.plist"
        if parent.name == "Contents" and version_plist.exists():
            try:
                xcode = read_plist(version_plist)[0]
                stamp["DTXcode"] = xcode_version_key(str(xcode["CFBundleShortVersionString"]))
                stamp["DTXcodeBuild"] = str(xcode["ProductBuildVersion"])
            except (OSError, KeyError, ValueError):
                pass
            break
    return stamp


# ------------------------------------------------------------------ main ----


def parse_args(argv: list[str]) -> argparse.Namespace:
    project = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--ipa", type=Path, default=project / "xtool/Stride.ipa", help="xtool's release .ipa")
    parser.add_argument("--out", type=Path, default=project / "xtool/Stride-AppStore.ipa", help="where to write")
    parser.add_argument("--project", type=Path, default=project, help="repo root")
    parser.add_argument("--assets", type=Path, help="Assets.car and friends (default <project>/Resources/AppStore)")
    parser.add_argument("--profiles", type=Path, action="append",
                        help="folder with App Store .mobileprovision files (repeatable; default <project>)")
    parser.add_argument("--app-entitlements", type=Path,
                        help="the app's App Store entitlements (default <project>/Stride.release.entitlements)")
    parser.add_argument("--cert", type=Path,
                        help="Apple Distribution certificate, .cer (DER) or PEM (default: the first .cer in <project> or a profiles folder)")
    parser.add_argument("--key", type=Path, help="its private key, PEM")
    parser.add_argument("--sdk", type=Path, default=Path.home() / ".config/xtool/darwin.xtoolsdk",
                        help="xtool's Darwin SDK, read for the DT* keys")
    parser.add_argument("--build-number", help="CFBundleVersion for the app and every extension")
    parser.add_argument("--rcodesign", default=os.environ.get("RCODESIGN"), help="path to rcodesign")
    parser.add_argument("--unsigned", action="store_true",
                        help="write the .ipa without signing it (App Store Connect will reject it)")
    parser.add_argument("--no-check", action="store_true", help="skip `xtool upload --check` at the end")
    return parser.parse_args(argv)


def find_rcodesign(explicit: str | None) -> str | None:
    for candidate in filter(None, [explicit, shutil.which("rcodesign"), str(Path.home() / ".local/bin/rcodesign")]):
        if os.access(candidate, os.X_OK):
            return candidate
    return None


def run(args: argparse.Namespace) -> int:
    project: Path = args.project.resolve()
    assets: Path = (args.assets or project / "Resources/AppStore").resolve()
    profile_dirs = [p.resolve() for p in (args.profiles or [project])]
    app_entitlements = (args.app_entitlements or project / "Stride.release.entitlements").resolve()

    if not args.ipa.is_file():
        raise Stop(f"{args.ipa} doesn't exist. Build it first: ~/run.sh --ipa")
    for needed in ("Assets.car", "Info-AppStore.plist"):
        if not (assets / needed).is_file():
            raise Stop(f"{assets / needed} is missing. Run ios.yml with appstore_assets ticked, then copy "
                       "the appstore-assets branch into Resources/AppStore/ (README.md, App Store from Linux).")

    signer = None if args.unsigned else find_rcodesign(args.rcodesign)
    if not args.unsigned and signer is None:
        raise Stop("rcodesign isn't installed, and App Store Connect only takes a signed app. "
                   "Install it (README.md, App Store from Linux) or pass --unsigned.")
    cert = key = None
    if signer:
        # The certificate usually sits with the profiles; look there too.
        cert_dirs = list(dict.fromkeys([project, *profile_dirs]))
        cert = args.cert or next((c for d in cert_dirs for c in sorted(d.glob("*.cer"))), None)
        key = args.key or Path.home() / "stride-dist.key"
        if cert is None or not cert.is_file():
            raise Stop("No distribution certificate. Put the .cer from the developer portal in "
                       f"{' or '.join(map(str, cert_dirs))}, or pass --cert.")
        if not key.is_file():
            raise Stop(f"No private key at {key}. Pass --key.")
        if key.stat().st_mode & 0o077:
            note(f"{key} can be read by other users. chmod 600 {key}")

    with tempfile.TemporaryDirectory(prefix="stride-appstore-") as scratch:
        work = Path(scratch)
        step(f"Unpacking {args.ipa.name}")
        extract_ipa(args.ipa, work)
        apps = sorted((work / "Payload").glob("*.app"))
        if len(apps) != 1:
            raise Stop(f"Expected one app in Payload/, found {len(apps)}")
        app = apps[0]
        info_path = app / "Info.plist"
        info, info_format = read_plist(info_path)
        app_id = info.get("CFBundleIdentifier", "")
        ok(f"{app.name} ({app_id}), version {info.get('CFBundleShortVersionString')} "
           f"build {info.get('CFBundleVersion')}")

        wanted = bundle_entitlements(project / "xtool.yml", project, app_entitlements)
        if app_id not in wanted:
            raise Stop(f"{app_id} isn't the bundle ID in xtool.yml ({', '.join(wanted)})")

        # 1. Compiled asset catalog and icons.
        step("Icon and asset catalog")
        stamp_source, _ = read_plist(assets / "Info-AppStore.plist")
        source_txt = assets / "SOURCE.txt"
        recorded = {}
        if source_txt.is_file():
            recorded = dict(line.split("=", 1) for line in source_txt.read_text().splitlines() if "=" in line)
        catalog = project / "Resources/Assets.xcassets"
        if catalog.is_dir() and recorded.get("catalog_sha256") and recorded["catalog_sha256"] != catalog_hash(catalog):
            note("Resources/Assets.xcassets changed since Assets.car was compiled. The upload will carry the "
                 "old icon until ios.yml's appstore_assets job runs again.")
        shutil.copy2(assets / "Assets.car", app / "Assets.car")
        icons = sorted(assets.glob("AppIcon*.png"))
        for icon in icons:
            shutil.copy2(icon, app / icon.name)
        # xtool's single loose icon; the asset catalog replaces it.
        if info.pop("CFBundleIconFile", None) and not (assets / "AppIcon.png").exists():
            (app / "AppIcon.png").unlink(missing_ok=True)
        for key_name in ("CFBundleIcons", "CFBundleIcons~ipad"):
            if key_name in stamp_source:
                info[key_name] = stamp_source[key_name]
        info["CFBundleIconName"] = "AppIcon"
        ok(f"Assets.car ({(app / 'Assets.car').stat().st_size // 1024} KB) and {len(icons)} icon files "
           f"from {recorded.get('commit', 'unknown commit')[:7]}")

        # 2. Xcode's Info.plist keys.
        step("Xcode keys in Info.plist")
        stamp = {k: stamp_source[k] for k in XCODE_KEYS if k in stamp_source}
        from_sdk = sdk_stamp(args.sdk)
        # Xcode writes the SDK build into both keys. Follow the SDK only if
        # the Mac build did the same.
        if "DTSDKBuild" in from_sdk and stamp.get("DTPlatformBuild") == stamp.get("DTSDKBuild"):
            from_sdk["DTPlatformBuild"] = from_sdk["DTSDKBuild"]
        differs = {k: (stamp.get(k), v) for k, v in from_sdk.items() if stamp.get(k) not in (None, v)}
        stamp.update(from_sdk)
        missing = [k for k in XCODE_KEYS if k not in stamp]
        if missing:
            raise Stop(f"No value for {', '.join(missing)}. Run ios.yml's appstore_assets job.")
        if from_sdk:
            ok(f"From your SDK: {from_sdk.get('DTSDKName')} ({from_sdk.get('DTSDKBuild', '?')}), "
               f"Xcode {from_sdk.get('DTXcode', '?')} ({from_sdk.get('DTXcodeBuild', '?')})")
        else:
            note(f"Couldn't read the SDK at {args.sdk}; using the values recorded on the Mac.")
        for k, (mac, local) in differs.items():
            note(f"{k}: your SDK says {local}, the Mac build said {mac}. Using {local}.")
        ok(f"BuildMachineOSBuild {stamp['BuildMachineOSBuild']} and DTCompiler from the Mac build "
           "(Linux has no equivalent)")

        build_number = args.build_number or os.environ.get("STRIDE_BUILD_NUMBER")
        bundles = [app] + sorted((app / "PlugIns").glob("*.appex"))

        # 3. Profiles, and extensions without one.
        step("App Store profiles")
        profiles = app_store_profiles(profile_dirs)
        chosen: dict[Path, Profile] = {}
        for bundle in bundles:
            bundle_info = read_plist(bundle / "Info.plist")[0]
            bundle_id = bundle_info.get("CFBundleIdentifier", "")
            profile = pick_profile(profiles, bundle_id)
            if profile is None:
                if bundle == app:
                    raise Stop(f"No App Store profile for {bundle_id} in {', '.join(map(str, profile_dirs))}. "
                               "Download it from Certificates, Identifiers & Profiles > Profiles.")
                note(f"Leaving out {bundle.name}: no App Store profile for {bundle_id}. "
                     "Make one in the developer portal and put it next to the others to include it.")
                shutil.rmtree(bundle)
                continue
            if cert is not None and profile.certificates:
                if certificate_der(cert) not in profile.certificates:
                    raise Stop(f"{profile.path.name} doesn't include the certificate {cert.name}. "
                               "Regenerate the profile with that certificate ticked.")
            chosen[bundle] = profile
            ok(f"{bundle.name}: {profile.name} ({profile.path.name})")
        bundles = [b for b in bundles if b in chosen]
        plugins = app / "PlugIns"
        if plugins.is_dir() and not any(plugins.iterdir()):
            # An empty PlugIns folder is left once every extension is out.
            plugins.rmdir()

        # Stamp, embed and work out entitlements per bundle.
        step("Entitlements")
        entitlement_files: dict[Path, Path] = {}
        for bundle in bundles:
            bundle_plist = bundle / "Info.plist"
            values, fmt = (info, info_format) if bundle == app else read_plist(bundle_plist)
            values.update(stamp)
            if build_number:
                values["CFBundleVersion"] = str(build_number)
            write_plist(bundle_plist, values, fmt)
            profile = chosen[bundle]
            shutil.copy2(profile.path, bundle / "embedded.mobileprovision")
            bundle_id = values["CFBundleIdentifier"]
            source = wanted.get(bundle_id)
            requested = read_plist(source)[0] if source and source.is_file() else {}
            entitlements, dropped = signing_entitlements(requested, profile, bundle_id)
            target = work / f"{bundle_id}.entitlements"
            write_plist(target, entitlements)
            entitlement_files[bundle] = target
            ok(f"{bundle.name}: {', '.join(sorted(k for k in entitlements if k not in PROFILE_OWNED)) or 'none extra'}")
            for key_name in dropped:
                note(f"{bundle.name}: left out {key_name}, which {profile.name} doesn't grant. "
                     "Enable it on the App ID and download the profile again to keep it.")
        if build_number:
            ok(f"Build number {build_number}")

        # 4. Sign: extensions first, then the app without touching them again.
        if signer:
            step("Signing with rcodesign")
            sign_bundles(signer, key, cert, [app] + [b for b in bundles if b != app], entitlement_files)
        else:
            note("Not signed (--unsigned). App Store Connect will reject this .ipa.")

        step("Packing")
        args.out.parent.mkdir(parents=True, exist_ok=True)
        make_ipa(work, args.out)
        ok(f"{args.out} ({args.out.stat().st_size / 1_048_576:.1f} MB)")

    if args.no_check:
        return 0
    xtool = shutil.which("xtool")
    if xtool is None:
        return 0
    step("xtool upload --check")
    result = subprocess.run([xtool, "upload", str(args.out), "--check"], capture_output=True, text=True)
    output = (result.stdout + result.stderr).strip()
    if "--check" in output and ("Unknown option" in output or "unexpected argument" in output.lower()):
        note("This xtool has no upload command, so the pre-check was skipped.")
        return 0
    print(output)
    if result.returncode != 0:
        print(_paint("31", "\nxtool's pre-check found problems; see above."), file=sys.stderr)
        return 1
    ok("Passed. Upload with: xtool upload " + str(args.out) + " --wait")
    return 0


def main(argv: list[str] | None = None) -> int:
    try:
        return run(parse_args(sys.argv[1:] if argv is None else argv))
    except Stop as problem:
        print(f"\n{_paint('31', 'Stopped:')} {problem}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
