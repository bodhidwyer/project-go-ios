#!/usr/bin/env python3
"""Tests for dev_sign.py. They build a fake app, profiles and rcodesign in a
temp folder, so they run anywhere with Python 3.9+:

    python3 tools/xtool/test_dev_sign.py
"""

from __future__ import annotations

import datetime as dt
import os
import plistlib
import shutil
import stat
import sys
import tempfile
import textwrap
import unittest
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
sys.path.insert(0, str(HERE))
import appstore_ipa  # noqa: E402
import dev_sign  # noqa: E402

TEAM = "TEAMID1234"
UDID = "00008150-0011223344556677"
DEV_CERT = b"0\x82\x05fake-development-certificate"
DIST_CERT = b"0\x82\x05fake-distribution-certificate"
APP = "dev.projectgo.stride"
GROUP = "group.dev.projectgo.stride"

FULL_APP = {
    "aps-environment": "development",
    "com.apple.developer.healthkit": True,
    "com.apple.developer.healthkit.access": [],
    "com.apple.developer.healthkit.background-delivery": True,
    "com.apple.developer.nfc.readersession.formats": ["NDEF", "TAG"],
    "com.apple.developer.weatherkit": True,
    "com.apple.security.application-groups": [GROUP],
}


def profile_bytes(bundle_id: str, entitlements: dict, *, development: bool = True,
                  devices=(UDID,), certs=(DEV_CERT,), team: str = TEAM,
                  expires: dt.datetime = dt.datetime(2099, 1, 1)) -> bytes:
    plist = {
        "Name": f"{bundle_id} Development",
        "TeamIdentifier": [team],
        "ExpirationDate": expires,
        "DeveloperCertificates": list(certs),
        "Entitlements": {"application-identifier": f"{team}.{bundle_id}",
                         "get-task-allow": development, **entitlements},
    }
    if development:
        plist["ProvisionedDevices"] = list(devices)
    return b"0\x80\x06\x09*\x86H" + plistlib.dumps(plist) + b"\x00\x00\xa0\x82signature"


class DevSignTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="dev-sign-test-"))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.project = self.tmp / "project"
        (self.project / "Extensions").mkdir(parents=True)
        for name in ("xtool.yml", "Stride.entitlements",
                     "Extensions/StrideWidgets.entitlements", "Extensions/StrideShare.entitlements"):
            shutil.copy2(REPO / name, self.project / name)

        # Both certificates sit in the project folder, as on the owner's PC.
        (self.project / "distribution.cer").write_bytes(DIST_CERT)
        (self.project / "development.cer").write_bytes(DEV_CERT)
        self.key = self.tmp / "dev.key"
        self.key.write_text("-----BEGIN PRIVATE KEY-----\nfake\n-----END PRIVATE KEY-----\n")
        self.key.chmod(0o600)

        self.write_profile("Stride_Dev", APP, FULL_APP)
        self.write_profile("Widgets_Dev", f"{APP}.widgets", {"com.apple.security.application-groups": [GROUP]})
        # An App Store profile for the share extension: never used here.
        self.write_profile("Share_AppStore", f"{APP}.share", {"beta-reports-active": True}, development=False)

        self.app = self.tmp / "xtool/Stride.app"
        self.write_app(self.app)

        # A stand-in rcodesign: logs its arguments, and keeps a copy of each
        # entitlements file, because the script's scratch folder is gone
        # once it finishes.
        self.log = self.tmp / "rcodesign.log"
        self.kept = self.tmp / "entitlements"
        self.kept.mkdir()
        self.signer = self.tmp / "rcodesign"
        self.signer.write_text(textwrap.dedent(f"""\
            #!{sys.executable}
            import shutil, sys
            from pathlib import Path
            args = sys.argv[1:]
            with open({str(self.log)!r}, "a") as log:
                log.write(" ".join(args) + "\\n")
            if "--entitlements-xml-file" in args:
                source = Path(args[args.index("--entitlements-xml-file") + 1])
                shutil.copy(source, Path({str(self.kept)!r}) / source.name)
            """))
        self.signer.chmod(0o755)
        self.out = self.tmp / "out/Stride-Dev.ipa"

    def write_profile(self, name: str, bundle_id: str, entitlements: dict, **options) -> Path:
        path = self.project / f"{name}.mobileprovision"
        path.write_bytes(profile_bytes(bundle_id, entitlements, **options))
        return path

    def write_app(self, app: Path, frameworks: bool = False) -> None:
        def info(bundle_id: str, executable: str) -> bytes:
            return plistlib.dumps({
                "CFBundleIdentifier": bundle_id,
                "CFBundleExecutable": executable,
                "CFBundleShortVersionString": "1.0.0",
                "CFBundleVersion": "1",
            }, fmt=plistlib.FMT_BINARY)

        app.mkdir(parents=True)
        (app / "Info.plist").write_bytes(info(APP, "Stride"))
        (app / "Stride").write_bytes(b"\xcf\xfa\xed\xfe app")
        (app / "Stride").chmod(0o755)
        for name, bundle_id in (("StrideWidgets", f"{APP}.widgets"), ("StrideShare", f"{APP}.share")):
            appex = app / "PlugIns" / f"{name}.appex"
            appex.mkdir(parents=True)
            (appex / "Info.plist").write_bytes(info(bundle_id, name))
            (appex / name).write_bytes(b"\xcf\xfa\xed\xfe appex")
            (appex / name).chmod(0o755)
        if frameworks:
            (app / "Frameworks/Kit.framework").mkdir(parents=True)
            (app / "Frameworks/Kit.framework/Kit").write_bytes(b"\xcf\xfa\xed\xfe framework")
            (app / "Frameworks/libHelper.dylib").write_bytes(b"\xcf\xfa\xed\xfe dylib")

    def run_script(self, *extra: str) -> int:
        return dev_sign.main([
            "--app", str(self.app), "--out", str(self.out), "--project", str(self.project),
            "--key", str(self.key), "--rcodesign", str(self.signer), "--udid", UDID, *extra,
        ])

    def unpacked(self) -> Path:
        dest = self.tmp / "unpacked"
        shutil.rmtree(dest, ignore_errors=True)
        appstore_ipa.extract_ipa(self.out, dest)
        return dest / "Payload/Stride.app"

    def entitlements_passed(self, bundle_suffix: str) -> dict:
        """The entitlements the last signing call for this bundle was given."""
        for line in reversed(self.log.read_text().splitlines()):
            if line.endswith(bundle_suffix) and "--entitlements-xml-file " in line:
                name = Path(line.split("--entitlements-xml-file ", 1)[1].split(" ", 1)[0]).name
                return plistlib.loads((self.kept / name).read_bytes())
        raise AssertionError(f"{bundle_suffix} wasn't signed")

    def test_full_run(self) -> None:
        self.assertEqual(self.run_script(), 0)
        app = self.unpacked()

        # The share extension has no development profile, so it's left out.
        self.assertFalse((app / "PlugIns/StrideShare.appex").exists())
        widgets = app / "PlugIns/StrideWidgets.appex"
        self.assertEqual((app / "embedded.mobileprovision").read_bytes(),
                         (self.project / "Stride_Dev.mobileprovision").read_bytes())
        self.assertEqual((widgets / "embedded.mobileprovision").read_bytes(),
                         (self.project / "Widgets_Dev.mobileprovision").read_bytes())
        self.assertTrue(os.stat(app / "Stride").st_mode & stat.S_IXUSR)

        # Signed with the development certificate, extensions first.
        calls = self.log.read_text().splitlines()
        self.assertEqual(len(calls), 2)
        self.assertTrue(calls[0].endswith("StrideWidgets.appex"))
        self.assertTrue(calls[1].endswith("Stride.app"))
        self.assertIn(f"--certificate-der-file {(self.project / 'development.cer').resolve()}", calls[1])
        self.assertIn("--exclude **", calls[1])

        app_ent = self.entitlements_passed("Stride.app")
        self.assertEqual(app_ent["application-identifier"], f"{TEAM}.{APP}")
        self.assertEqual(app_ent["com.apple.developer.team-identifier"], TEAM)
        self.assertIs(app_ent["get-task-allow"], True)
        self.assertEqual(app_ent["aps-environment"], "development")
        self.assertIs(app_ent["com.apple.developer.weatherkit"], True)
        self.assertEqual(app_ent["com.apple.developer.nfc.readersession.formats"], ["NDEF"])
        self.assertEqual(app_ent["com.apple.security.application-groups"], [GROUP])
        self.assertIs(app_ent["com.apple.developer.healthkit.background-delivery"], True)
        self.assertNotIn("beta-reports-active", app_ent)
        widget_ent = self.entitlements_passed("StrideWidgets.appex")
        self.assertEqual(widget_ent["application-identifier"], f"{TEAM}.{APP}.widgets")
        self.assertEqual(widget_ent["com.apple.security.application-groups"], [GROUP])

        # The input app isn't touched.
        self.assertFalse((self.app / "embedded.mobileprovision").exists())
        self.assertTrue((self.app / "PlugIns/StrideShare.appex").exists())

    def test_stops_when_the_profile_lacks_a_capability(self) -> None:
        without = {k: v for k, v in FULL_APP.items()
                   if k not in ("com.apple.developer.weatherkit", "com.apple.developer.nfc.readersession.formats")}
        without["com.apple.security.application-groups"] = []
        self.write_profile("Stride_Dev", APP, without)
        self.assertEqual(self.run_script(), 1)
        self.assertFalse(self.out.exists())
        self.assertFalse(self.log.exists())

    def test_allow_missing_signs_without_them(self) -> None:
        without = {k: v for k, v in FULL_APP.items() if k != "com.apple.developer.weatherkit"}
        self.write_profile("Stride_Dev", APP, without)
        self.assertEqual(self.run_script("--allow-missing"), 0)
        app_ent = self.entitlements_passed("Stride.app")
        self.assertNotIn("com.apple.developer.weatherkit", app_ent)
        self.assertEqual(app_ent["com.apple.developer.nfc.readersession.formats"], ["NDEF"])

    def test_healthkit_access_can_be_absent_from_the_profile(self) -> None:
        # Stride asks for an empty list, which needs nothing from the profile.
        self.write_profile("Stride_Dev", APP, {k: v for k, v in FULL_APP.items()
                                               if k != "com.apple.developer.healthkit.access"})
        self.assertEqual(self.run_script(), 0)

    def test_app_store_profile_is_never_used(self) -> None:
        (self.project / "Stride_Dev.mobileprovision").unlink()
        self.write_profile("Stride_AppStore", APP, {**FULL_APP, "aps-environment": "production"},
                           development=False, certs=(DIST_CERT,))
        self.assertEqual(self.run_script(), 1)
        self.assertFalse(self.out.exists())

    def test_iphone_must_be_in_the_profile(self) -> None:
        self.assertEqual(self.run_script("--udid", "00008150-FFFFFFFFFFFFFFFF"), 1)
        self.assertFalse(self.out.exists())

    def test_team_must_match_when_given(self) -> None:
        self.assertEqual(self.run_script("--team", "OTHERTEAM1"), 1)
        self.assertEqual(self.run_script("--team", TEAM), 0)

    def test_profiles_from_two_teams_are_refused(self) -> None:
        self.write_profile("Widgets_Dev", f"{APP}.widgets", {"com.apple.security.application-groups": [GROUP]},
                           team="OTHERTEAM1")
        self.assertEqual(self.run_script(), 1)

    def test_certificate_must_be_in_the_profile(self) -> None:
        (self.project / "development.cer").write_bytes(b"0\x82another certificate")
        self.assertEqual(self.run_script(), 1)
        self.assertEqual(self.run_script("--cert", str(self.project / "development.cer")), 1)

    def test_expired_profile_is_skipped(self) -> None:
        self.write_profile("Stride_Dev", APP, FULL_APP, expires=dt.datetime(2020, 1, 1))
        self.assertEqual(self.run_script(), 1)

    def test_missing_key_stops(self) -> None:
        self.key.unlink()
        self.assertEqual(self.run_script(), 1)

    def test_frameworks_are_signed_before_their_bundle(self) -> None:
        shutil.rmtree(self.app)
        self.write_app(self.app, frameworks=True)
        self.assertEqual(self.run_script(), 0)
        calls = self.log.read_text().splitlines()
        self.assertEqual(len(calls), 4)
        self.assertTrue(calls[0].endswith("StrideWidgets.appex"))
        self.assertTrue(calls[1].endswith("Frameworks/Kit.framework"))
        self.assertIn("--exclude **", calls[1])
        self.assertTrue(calls[2].endswith("Frameworks/libHelper.dylib"))
        self.assertNotIn("--entitlements-xml-file", calls[2])
        self.assertTrue(calls[3].endswith("Stride.app"))

    def test_unsigned_needs_no_certificate_or_signer(self) -> None:
        self.key.unlink()
        code = dev_sign.main([
            "--app", str(self.app), "--out", str(self.out), "--project", str(self.project),
            "--udid", UDID, "--unsigned",
        ])
        self.assertEqual(code, 0)
        self.assertFalse(self.log.exists())
        self.assertTrue((self.unpacked() / "embedded.mobileprovision").exists())

    def test_running_twice_gives_the_same_result(self) -> None:
        self.assertEqual(self.run_script(), 0)
        first = sorted((i.filename, i.CRC) for i in zipfile.ZipFile(self.out).infolist())
        self.assertEqual(self.run_script(), 0)
        second = sorted((i.filename, i.CRC) for i in zipfile.ZipFile(self.out).infolist())
        self.assertEqual(first, second)


if __name__ == "__main__":
    unittest.main(verbosity=2)
