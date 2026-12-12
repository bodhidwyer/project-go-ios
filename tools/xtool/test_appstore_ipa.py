#!/usr/bin/env python3
"""Tests for appstore_ipa.py. They build a fake .ipa, profiles and SDK in a
temp folder, so they run anywhere with Python 3.9+:

    python3 tools/xtool/test_appstore_ipa.py
"""

from __future__ import annotations

import os
import plistlib
import shutil
import stat
import subprocess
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

TEAM = "TEAMID1234"
CERT = b"0\x82\x05fake-distribution-certificate"
XCODE_STAMP = {
    "BuildMachineOSBuild": "25A100",
    "DTCompiler": "com.apple.compilers.llvm.clang.1_0",
    "DTPlatformBuild": "24A90000",
    "DTPlatformName": "iphoneos",
    "DTPlatformVersion": "27.1",
    "DTSDKBuild": "24A90000",
    "DTSDKName": "iphoneos27.1",
    "DTXcode": "2710",
    "DTXcodeBuild": "27A9275",
}


def profile_bytes(bundle_id: str, entitlements: dict, *, devices: bool = False, certs=(CERT,)) -> bytes:
    plist = {
        "Name": f"{bundle_id} AppStore",
        "TeamIdentifier": [TEAM],
        "ExpirationDate": __import__("datetime").datetime(2099, 1, 1),
        "DeveloperCertificates": list(certs),
        "Entitlements": {"application-identifier": f"{TEAM}.{bundle_id}", **entitlements},
    }
    if devices:
        plist["ProvisionedDevices"] = ["00008030-000000000000002E"]
    # Real profiles wrap the XML in a CMS envelope; some binary on each side
    # is enough to prove the parser finds it.
    return b"0\x80\x06\x09*\x86H" + plistlib.dumps(plist) + b"\x00\x00\xa0\x82signature"


class AppStoreIPATests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="appstore-ipa-test-"))
        self.addCleanup(shutil.rmtree, self.tmp)
        self.project = self.tmp / "project"
        (self.project / "Extensions").mkdir(parents=True)
        for name in ("xtool.yml", "Stride.release.entitlements",
                     "Extensions/StrideWidgets.entitlements", "Extensions/StrideShare.entitlements"):
            shutil.copy2(REPO / name, self.project / name)
        shutil.copytree(REPO / "Resources/Assets.xcassets", self.project / "Resources/Assets.xcassets")

        self.assets = self.project / "Resources/AppStore"
        self.assets.mkdir(parents=True)
        (self.assets / "Assets.car").write_bytes(b"compiled catalog")
        (self.assets / "AppIcon60x60@2x.png").write_bytes(b"png")
        icons = {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon60x60"], "CFBundleIconName": "AppIcon"}}
        appstore_ipa.write_plist(self.assets / "Info-AppStore.plist", {"CFBundleIcons": icons, **XCODE_STAMP})
        catalog = appstore_ipa.catalog_hash(self.project / "Resources/Assets.xcassets")
        (self.assets / "SOURCE.txt").write_text(f"commit=abcdef1234\ncatalog_sha256={catalog}\n")

        self.cert = self.project / "distribution.cer"
        self.cert.write_bytes(CERT)
        self.key = self.tmp / "dist.key"
        self.key.write_text("-----BEGIN PRIVATE KEY-----\nfake\n-----END PRIVATE KEY-----\n")
        self.key.chmod(0o600)

        (self.project / "Stride_AppStore.mobileprovision").write_bytes(profile_bytes("dev.projectgo.stride", {
            "aps-environment": "production",
            "beta-reports-active": True,
            "com.apple.developer.healthkit": True,
            "com.apple.developer.healthkit.access": ["health-records"],
            "com.apple.security.application-groups": [],
            "get-task-allow": False,
        }))
        (self.project / "Widgets.mobileprovision").write_bytes(profile_bytes("dev.projectgo.stride.widgets", {
            "com.apple.security.application-groups": ["group.dev.projectgo.stride"],
            "beta-reports-active": True,
        }))
        (self.project / "Dev.mobileprovision").write_bytes(
            profile_bytes("dev.projectgo.stride.share", {"get-task-allow": True}, devices=True))

        self.ipa = self.tmp / "Stride.ipa"
        self.write_ipa(self.ipa)

        self.log = self.tmp / "rcodesign.log"
        self.signer = self.tmp / "rcodesign"
        self.signer.write_text(textwrap.dedent(f"""\
            #!{sys.executable}
            import sys
            with open({str(self.log)!r}, "a") as log:
                log.write(" ".join(sys.argv[1:]) + "\\n")
            """))
        self.signer.chmod(0o755)
        self.out = self.tmp / "out/Stride-AppStore.ipa"

    def write_ipa(self, path: Path, extra: dict[str, bytes] | None = None) -> None:
        def info(bundle_id: str, executable: str) -> bytes:
            return plistlib.dumps({
                "CFBundleIdentifier": bundle_id,
                "CFBundleExecutable": executable,
                "CFBundleShortVersionString": "1.0.0",
                "CFBundleVersion": "1",
                "CFBundleIconFile": "AppIcon",
            }, fmt=plistlib.FMT_BINARY)

        def add(archive: zipfile.ZipFile, name: str, data: bytes, mode: int = 0o644) -> None:
            entry = zipfile.ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = (stat.S_IFREG | mode) << 16
            archive.writestr(entry, data)

        with zipfile.ZipFile(path, "w") as archive:
            app = "Payload/Stride.app/"
            add(archive, app + "Info.plist", info("dev.projectgo.stride", "Stride"))
            add(archive, app + "Stride", b"\xcf\xfa\xed\xfe app", 0o755)
            add(archive, app + "AppIcon.png", b"xtool icon")
            for name, bundle_id in (("StrideWidgets", "dev.projectgo.stride.widgets"),
                                    ("StrideShare", "dev.projectgo.stride.share")):
                appex = f"{app}PlugIns/{name}.appex/"
                add(archive, appex + "Info.plist", info(bundle_id, name))
                add(archive, appex + name, b"\xcf\xfa\xed\xfe appex", 0o755)
            for name, data in (extra or {}).items():
                add(archive, name, data)

    def run_script(self, *extra: str) -> int:
        return appstore_ipa.main([
            "--ipa", str(self.ipa), "--out", str(self.out), "--project", str(self.project),
            "--cert", str(self.cert), "--key", str(self.key), "--rcodesign", str(self.signer),
            "--sdk", str(self.tmp / "no-sdk"), "--no-check", *extra,
        ])

    def unpacked(self) -> Path:
        dest = self.tmp / "unpacked"
        shutil.rmtree(dest, ignore_errors=True)
        appstore_ipa.extract_ipa(self.out, dest)
        return dest / "Payload/Stride.app"

    def test_full_run(self) -> None:
        self.assertEqual(self.run_script("--build-number", "42"), 0)
        app = self.unpacked()

        info = appstore_ipa.read_plist(app / "Info.plist")[0]
        self.assertEqual(info["CFBundleIconName"], "AppIcon")
        self.assertIn("CFBundleIcons", info)
        self.assertNotIn("CFBundleIconFile", info)
        self.assertFalse((app / "AppIcon.png").exists())
        self.assertEqual((app / "Assets.car").read_bytes(), b"compiled catalog")
        self.assertTrue((app / "AppIcon60x60@2x.png").exists())
        for key, value in XCODE_STAMP.items():
            self.assertEqual(info[key], value, key)
        self.assertEqual(info["CFBundleVersion"], "42")

        # The share extension has only a development profile, so it's left out.
        self.assertFalse((app / "PlugIns/StrideShare.appex").exists())
        widgets = app / "PlugIns/StrideWidgets.appex"
        widget_info = appstore_ipa.read_plist(widgets / "Info.plist")[0]
        self.assertEqual(widget_info["CFBundleVersion"], "42")
        self.assertEqual(widget_info["DTXcodeBuild"], "27A9275")
        self.assertEqual((widgets / "embedded.mobileprovision").read_bytes(),
                         (self.project / "Widgets.mobileprovision").read_bytes())
        self.assertEqual((app / "embedded.mobileprovision").read_bytes(),
                         (self.project / "Stride_AppStore.mobileprovision").read_bytes())

        # Executables keep +x through unzip and zip.
        self.assertTrue(os.stat(app / "Stride").st_mode & stat.S_IXUSR)
        self.assertTrue(os.stat(widgets / "StrideWidgets").st_mode & stat.S_IXUSR)

        # Extensions are signed before the app, and the app pass leaves them alone.
        calls = self.log.read_text().splitlines()
        self.assertEqual(len(calls), 2)
        self.assertTrue(calls[0].endswith("StrideWidgets.appex"))
        self.assertIn("--certificate-der-file", calls[0])
        self.assertIn("--exclude **", calls[1])
        self.assertTrue(calls[1].endswith("Stride.app"))

    def test_entitlements_follow_the_profile(self) -> None:
        requested = appstore_ipa.read_plist(REPO / "Stride.release.entitlements")[0]
        profile = appstore_ipa.app_store_profiles([self.project])
        app_profile = appstore_ipa.pick_profile(profile, "dev.projectgo.stride")
        result, dropped = appstore_ipa.signing_entitlements(requested, app_profile, "dev.projectgo.stride")
        self.assertEqual(result["application-identifier"], f"{TEAM}.dev.projectgo.stride")
        self.assertEqual(result["com.apple.developer.team-identifier"], TEAM)
        self.assertEqual(result["aps-environment"], "production")
        self.assertIs(result["beta-reports-active"], True)
        self.assertIs(result["get-task-allow"], False)
        self.assertEqual(result["com.apple.developer.healthkit.access"], [])
        # Not granted by this profile: NFC, WeatherKit, and the App Group (empty list).
        for key in ("com.apple.developer.nfc.readersession.formats", "com.apple.developer.weatherkit",
                    "com.apple.security.application-groups"):
            self.assertNotIn(key, result)
            self.assertIn(key, dropped)

    def test_no_empty_plugins_folder_when_every_extension_is_left_out(self) -> None:
        (self.project / "Widgets.mobileprovision").unlink()
        self.assertEqual(self.run_script(), 0)
        app = self.unpacked()
        self.assertFalse((app / "PlugIns").exists())
        with zipfile.ZipFile(self.out) as archive:
            self.assertFalse(any("PlugIns" in name for name in archive.namelist()))
        self.assertEqual(len(self.log.read_text().splitlines()), 1)

    def test_certificate_is_found_next_to_the_profiles(self) -> None:
        profiles = self.tmp / "signing"
        profiles.mkdir()
        for item in list(self.project.glob("*.mobileprovision")) + [self.cert]:
            shutil.move(str(item), profiles / item.name)
        code = appstore_ipa.main([
            "--ipa", str(self.ipa), "--out", str(self.out), "--project", str(self.project),
            "--profiles", str(profiles), "--key", str(self.key), "--rcodesign", str(self.signer),
            "--sdk", str(self.tmp / "no-sdk"), "--no-check",
        ])
        self.assertEqual(code, 0)
        # The script resolves folders, and on macOS the temp folder is a symlink.
        self.assertIn(f"--certificate-der-file {(profiles / 'distribution.cer').resolve()}", self.log.read_text())

    def test_development_profiles_are_never_used(self) -> None:
        (self.project / "Stride_AppStore.mobileprovision").write_bytes(
            profile_bytes("dev.projectgo.stride", {"get-task-allow": True}, devices=True))
        self.assertEqual(self.run_script(), 1)
        self.assertFalse(self.out.exists())

    def test_certificate_must_be_in_the_profile(self) -> None:
        self.cert.write_bytes(b"0\x82another certificate")
        self.assertEqual(self.run_script(), 1)

    def test_unsigned_needs_no_certificate_or_signer(self) -> None:
        code = appstore_ipa.main([
            "--ipa", str(self.ipa), "--out", str(self.out), "--project", str(self.project),
            "--sdk", str(self.tmp / "no-sdk"), "--no-check", "--unsigned",
        ])
        self.assertEqual(code, 0)
        self.assertFalse(self.log.exists())
        self.assertTrue((self.unpacked() / "embedded.mobileprovision").exists())

    def test_sdk_values_win_over_the_mac_build(self) -> None:
        sdk_root = self.tmp / "darwin.xtoolsdk"
        contents = sdk_root / "Xcode.app/Contents"
        sdk = contents / "Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk"
        (sdk / "System/Library/CoreServices").mkdir(parents=True)
        (sdk / "SDKSettings.json").write_text('{"Version": "27.2", "CanonicalName": "iphoneos27.2"}')
        appstore_ipa.write_plist(sdk / "System/Library/CoreServices/SystemVersion.plist",
                                 {"ProductBuildVersion": "24B11111"})
        appstore_ipa.write_plist(contents / "version.plist",
                                 {"CFBundleShortVersionString": "27.2", "ProductBuildVersion": "27B5000"})
        code = appstore_ipa.main([
            "--ipa", str(self.ipa), "--out", str(self.out), "--project", str(self.project),
            "--sdk", str(sdk_root), "--no-check", "--unsigned",
        ])
        self.assertEqual(code, 0)
        info = appstore_ipa.read_plist(self.unpacked() / "Info.plist")[0]
        self.assertEqual(info["DTSDKName"], "iphoneos27.2")
        self.assertEqual(info["DTSDKBuild"], "24B11111")
        self.assertEqual(info["DTPlatformBuild"], "24B11111")
        self.assertEqual(info["DTXcode"], "2720")
        self.assertEqual(info["DTXcodeBuild"], "27B5000")
        self.assertEqual(info["BuildMachineOSBuild"], "25A100")

    def test_refuses_paths_outside_the_archive(self) -> None:
        self.write_ipa(self.ipa, extra={"../escape.txt": b"nope"})
        self.assertEqual(self.run_script(), 1)
        self.assertFalse((self.tmp / "escape.txt").exists())

    def test_running_twice_gives_the_same_result(self) -> None:
        self.assertEqual(self.run_script("--build-number", "7"), 0)
        first = sorted((i.filename, i.CRC) for i in zipfile.ZipFile(self.out).infolist())
        self.assertEqual(self.run_script("--build-number", "7"), 0)
        second = sorted((i.filename, i.CRC) for i in zipfile.ZipFile(self.out).infolist())
        self.assertEqual(first, second)

    def test_catalog_hash_matches_the_shell_recipe(self) -> None:
        tool = "sha256sum" if shutil.which("sha256sum") else "shasum -a 256"
        script = (f"cd {self.project / 'Resources'} && find Assets.xcassets -type f -print0 "
                  f"| LC_ALL=C sort -z | xargs -0 {tool} | {tool} | cut -d' ' -f1")
        shell = subprocess.run(["bash", "-c", script], capture_output=True, text=True, check=True).stdout.strip()
        self.assertEqual(appstore_ipa.catalog_hash(self.project / "Resources/Assets.xcassets"), shell)

    def test_xcode_version_key(self) -> None:
        self.assertEqual(appstore_ipa.xcode_version_key("27.1"), "2710")
        self.assertEqual(appstore_ipa.xcode_version_key("16.2.1"), "1621")
        self.assertEqual(appstore_ipa.xcode_version_key("9.4"), "0940")


if __name__ == "__main__":
    unittest.main(verbosity=2)
