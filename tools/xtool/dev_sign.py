#!/usr/bin/env python3
"""Sign xtool's build with your team's development profile, ready to install.

xtool's own install step (`xtool dev`, `xtool install`) always registers
its own XTL- App ID, makes its own profile and signs the app again, and it
has no option to use a profile you supply. So run.sh asks xtool only to
build (`xtool dev build`), and this script does the rest:

  1. Picks a development profile for the app and for each extension from
     the profiles folder. Extensions without one are left out.
  2. Checks each profile: not expired, the same team, this iPhone listed,
     and the signing certificate included.
  3. Works out each bundle's entitlements: everything the repo asks for
     (Stride.entitlements and the extensions' files), which the profile has
     to grant, plus the team, application-identifier and get-task-allow
     from the profile. A capability the profile lacks stops the script,
     unless --allow-missing says to sign without it.
  4. Embeds the profile and signs with your Apple Development certificate
     through rcodesign.
  5. Zips a .ipa that ideviceinstaller installs as it is.

run.sh calls this for every phone build. The input app is never changed.
Standard library only; the helpers are shared with appstore_ipa.py.
"""

from __future__ import annotations

import argparse
import datetime as dt
import os
import shutil
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from appstore_ipa import (  # noqa: E402
    PROFILE_OWNED,
    Profile,
    Stop,
    _paint,
    bundle_entitlements,
    certificate_der,
    find_rcodesign,
    make_ipa,
    note,
    ok,
    pick_profile,
    read_plist,
    read_profile,
    sign_bundles,
    signing_entitlements,
    step,
    write_plist,
)


def development_profiles(folders: list[Path]) -> tuple[list[Profile], dict[Path, list[str]]]:
    """Development profiles in folders, and the devices each one lists."""
    found: list[Profile] = []
    devices: dict[Path, list[str]] = {}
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
            listed = plist.get("ProvisionedDevices")
            if entitlements.get("get-task-allow") is not True or not isinstance(listed, list):
                # App Store, ad hoc and enterprise profiles belong elsewhere.
                continue
            expires = plist.get("ExpirationDate")
            if isinstance(expires, dt.datetime) and expires < now:
                note(f"Skipping {path.name}: it expired on {expires:%Y-%m-%d}")
                continue
            team, _, app_id = str(entitlements.get("application-identifier", "")).partition(".")
            if not team or not app_id:
                note(f"Skipping {path.name}: it has no application-identifier")
                continue
            profile = Profile(
                path=path,
                name=str(plist.get("Name", path.stem)),
                team=team,
                app_id=app_id,
                entitlements=entitlements,
                certificates=[bytes(c) for c in plist.get("DeveloperCertificates", [])],
                expires=expires if isinstance(expires, dt.datetime) else None,
            )
            found.append(profile)
            devices[path] = [str(d) for d in listed]
    return found, devices


def find_certificate(explicit: Path | None, folders: list[Path], profile: Profile) -> Path:
    """The certificate to sign with: --cert, or the .cer in folders that the
    profile was made with. The distribution .cer can sit in the same folder."""
    if explicit is not None:
        if not explicit.is_file():
            raise Stop(f"No certificate at {explicit}")
        return explicit
    candidates = [c for folder in folders for c in sorted(folder.glob("*.cer"))]
    for candidate in candidates:
        if certificate_der(candidate) in profile.certificates:
            return candidate
    looked = ", ".join(c.name for c in candidates) or "none"
    raise Stop(f"No Apple Development certificate from {profile.name} in {', '.join(map(str, folders))} "
               f"(found: {looked}). Download the certificate the profile was made with from "
               "Certificates, Identifiers & Profiles > Certificates and put the .cer there, or pass --cert.")


def parse_args(argv: list[str]) -> argparse.Namespace:
    project = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--app", type=Path, default=project / "xtool/Stride.app",
                        help="the app `xtool dev build` wrote")
    parser.add_argument("--out", type=Path, default=project / "xtool/Stride-Dev.ipa", help="where to write")
    parser.add_argument("--project", type=Path, default=project, help="repo root")
    parser.add_argument("--profiles", type=Path, action="append",
                        help="folder with development .mobileprovision files (repeatable; default <project>)")
    parser.add_argument("--app-entitlements", type=Path,
                        help="the app's entitlements (default <project>/Stride.entitlements)")
    parser.add_argument("--cert", type=Path,
                        help="Apple Development certificate, .cer (DER) or PEM (default: the .cer the profile lists)")
    parser.add_argument("--key", type=Path, default=Path.home() / "stride-dev.key", help="its private key, PEM")
    parser.add_argument("--udid", help="the iPhone's UDID; checked against the profile's devices")
    parser.add_argument("--team", default=os.environ.get("STRIDE_TEAM_ID") or None,
                        help="the team the profiles must belong to (default $STRIDE_TEAM_ID, if set)")
    parser.add_argument("--allow-missing", action="store_true",
                        help="sign without the capabilities a profile doesn't grant, instead of stopping")
    parser.add_argument("--rcodesign", default=os.environ.get("RCODESIGN"), help="path to rcodesign")
    parser.add_argument("--unsigned", action="store_true",
                        help="write the .ipa without signing it (for CI; iOS won't install it)")
    return parser.parse_args(argv)


def run(args: argparse.Namespace) -> int:
    project: Path = args.project.resolve()
    profile_dirs = [p.resolve() for p in (args.profiles or [project])]
    app_entitlements = (args.app_entitlements or project / "Stride.entitlements").resolve()

    if not (args.app / "Info.plist").is_file():
        raise Stop(f"{args.app} isn't an app xtool built. Build it first: xtool dev build")

    signer = None if args.unsigned else find_rcodesign(args.rcodesign)
    if not args.unsigned and signer is None:
        raise Stop("rcodesign isn't installed. Install it (README.md, App Store from Linux) and run this again.")

    wanted = bundle_entitlements(project / "xtool.yml", project, app_entitlements)

    with tempfile.TemporaryDirectory(prefix="stride-dev-") as scratch:
        work = Path(scratch)
        app = work / "Payload" / args.app.name
        shutil.copytree(args.app, app, symlinks=True)
        info = read_plist(app / "Info.plist")[0]
        app_id = info.get("CFBundleIdentifier", "")
        ok(f"{app.name} ({app_id}), version {info.get('CFBundleShortVersionString')} "
           f"build {info.get('CFBundleVersion')}")
        if app_id not in wanted:
            raise Stop(f"{app_id} isn't the bundle ID in xtool.yml ({', '.join(wanted)})")

        step("Development profiles")
        profiles, devices = development_profiles(profile_dirs)
        bundles = [app] + sorted((app / "PlugIns").glob("*.appex"))
        chosen: dict[Path, Profile] = {}
        for bundle in bundles:
            bundle_id = read_plist(bundle / "Info.plist")[0].get("CFBundleIdentifier", "")
            profile = pick_profile(profiles, bundle_id)
            if profile is None:
                if bundle == app:
                    raise Stop(f"No development profile for {bundle_id} in {', '.join(map(str, profile_dirs))}. "
                               "Download it from Certificates, Identifiers & Profiles > Profiles and save it "
                               "there (any name ending in .mobileprovision).")
                note(f"Leaving out {bundle.name}: no development profile for {bundle_id}. "
                     "Make one in the developer portal and put it next to the app's to include it.")
                shutil.rmtree(bundle)
                continue
            chosen[bundle] = profile
            expiry = f", expires {profile.expires:%Y-%m-%d}" if profile.expires else ""
            ok(f"{bundle.name}: {profile.name} ({profile.path.name}{expiry})")
        bundles = [b for b in bundles if b in chosen]
        plugins = app / "PlugIns"
        if plugins.is_dir() and not any(plugins.iterdir()):
            plugins.rmdir()

        app_profile = chosen[app]
        teams = {p.team for p in chosen.values()}
        if len(teams) > 1:
            raise Stop("The profiles belong to different teams. Use profiles from one team only.")
        if args.team and args.team != app_profile.team:
            raise Stop(f"{app_profile.name} belongs to another team than STRIDE_TEAM_ID. "
                       "Download the profile from the right team.")
        ok("All from one team (the team comes from the profiles)")

        if args.udid:
            for profile in chosen.values():
                if args.udid not in devices[profile.path]:
                    raise Stop(f"This iPhone ({args.udid}) isn't in {profile.name}. Add it under Devices in "
                               "the developer portal, edit the profile to include it, then download it again.")
            ok("This iPhone is in every profile")

        cert = key = None
        if signer:
            cert = find_certificate(args.cert, list(dict.fromkeys([project, *profile_dirs])), app_profile)
            for profile in chosen.values():
                if profile.certificates and certificate_der(cert) not in profile.certificates:
                    raise Stop(f"{profile.name} doesn't include the certificate {cert.name}. "
                               "Edit the profile, tick that certificate, then download it again.")
            key = args.key
            if not key.is_file():
                raise Stop(f"No private key at {key}. It's the key the Apple Development certificate was "
                           "made from. Pass --key, or set STRIDE_DEV_KEY for run.sh.")
            if key.stat().st_mode & 0o077:
                note(f"{key} can be read by other users. chmod 600 {key}")
            ok(f"Certificate {cert.name}, key {key}")

        step("Entitlements")
        entitlement_files: dict[Path, Path] = {}
        missing: list[str] = []
        for bundle in bundles:
            profile = chosen[bundle]
            shutil.copy2(profile.path, bundle / "embedded.mobileprovision")
            bundle_id = read_plist(bundle / "Info.plist")[0]["CFBundleIdentifier"]
            source = wanted.get(bundle_id)
            requested = read_plist(source)[0] if source and source.is_file() else {}
            entitlements, dropped = signing_entitlements(requested, profile, bundle_id)
            target = work / f"{bundle_id}.entitlements"
            write_plist(target, entitlements)
            entitlement_files[bundle] = target
            extra = sorted(k for k in entitlements if k not in PROFILE_OWNED)
            ok(f"{bundle.name}: {', '.join(extra) or 'none extra'}")
            missing += [f"{bundle.name}: {key_name}" for key_name in dropped]
        if missing:
            listing = "\n    ".join(missing)
            if not args.allow_missing:
                raise Stop(f"The profiles don't grant everything the app asks for:\n    {listing}\n"
                           "  Turn these on for the App ID (Certificates, Identifiers & Profiles > Identifiers), "
                           "then download the profile again: editing an App ID doesn't update profiles already "
                           "downloaded. To install without them for now, use --allow-missing "
                           "(run.sh --allow-missing-capabilities).")
            for line in missing:
                note(f"Left out {line}, which its profile doesn't grant (--allow-missing)")

        if signer:
            step("Signing with rcodesign")
            sign_bundles(signer, key, cert, bundles, entitlement_files)
        else:
            note("Not signed (--unsigned). iOS won't install this .ipa.")

        step("Packing")
        args.out.parent.mkdir(parents=True, exist_ok=True)
        make_ipa(work, args.out)
        ok(f"{args.out} ({args.out.stat().st_size / 1_048_576:.1f} MB)")
    return 0


def main(argv: list[str] | None = None) -> int:
    try:
        return run(parse_args(sys.argv[1:] if argv is None else argv))
    except Stop as problem:
        print(f"\n{_paint('31', 'Stopped:')} {problem}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
