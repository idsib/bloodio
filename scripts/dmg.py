#!/usr/bin/env python3
"""Build a Finder disk image and test the app from a fresh read-only mount."""
from contextlib import contextmanager
from pathlib import Path
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory
import argparse
import hashlib
import json
import os
import platform
import shutil
import time

from ds_store import DSStore
from mac_alias import Alias

root = Path(__file__).resolve().parents[1]
art = root / "assets/branding"
arch = platform.machine()
positions = {"Bloodio.app": (166, 210), "Applications": (474, 210)}
bounds = "{{160, 160}, {640, 396}}"


@contextmanager
def mounted(image, folder, readonly=False):
    flags = ["-readonly"] if readonly else []
    check_call(["hdiutil", "attach", "-quiet", "-nobrowse", "-noautoopen",
                *flags, "-mountpoint", folder, image])
    try:
        yield folder
    finally:
        # Finder and signature validation can briefly retain the mounted app.
        detach = ["hdiutil", "detach", "-quiet", folder]
        for delay in (0.25, 0.5, 1, 2):
            if run(detach).returncode == 0:
                break
            time.sleep(delay)
        else:
            check_call(detach)


def layout(volume):
    background = volume / ".background/installer.png"
    background.parent.mkdir()
    shutil.copyfile(art / "installer.png", background)
    shutil.copyfile(art / "Bloodio.icns", volume / ".VolumeIcon.icns")
    check_call(["SetFile", "-a", "C", volume])
    alias = Alias.for_file(str(background.resolve()))
    # Keep the temporary build path out of the Finder alias.
    alias.volume.posix_path = b"/Volumes/Bloodio"
    with DSStore.open(str(volume / ".DS_Store"), "w+") as store:
        store["."]["vSrn"] = ("long", 1)
        store["."]["icvl"] = ("type", b"icnv")
        store["."]["bwsp"] = {
            "WindowBounds": bounds, "ShowStatusBar": False, "ShowToolbar": False,
            "ShowPathbar": False, "ShowSidebar": False, "ShowTabView": False,
            "ContainerShowSidebar": False, "SidebarWidth": 0,
        }
        store["."]["icvp"] = {
            "viewOptionsVersion": 1, "arrangeBy": "none", "labelOnBottom": True,
            "showIconPreview": False, "showItemInfo": False, "textSize": 14.0,
            "iconSize": 124.0, "gridSpacing": 100.0, "backgroundType": 2,
            "backgroundImageAlias": alias.to_bytes(),
            "backgroundColorRed": 0.0, "backgroundColorGreen": 0.0, "backgroundColorBlue": 0.0,
        }
        for item, location in positions.items():
            store[item]["Iloc"] = location


def verify(image):
    check_call(["hdiutil", "verify", "-quiet", image])
    with TemporaryDirectory() as work, mounted(image, Path(work) / "check", True) as volume:
        assert os.readlink(volume / "Applications") == "/Applications"
        assert (volume / ".background/installer.png").read_bytes() == (art / "installer.png").read_bytes()
        assert (volume / ".VolumeIcon.icns").read_bytes() == (art / "Bloodio.icns").read_bytes()
        assert "C" in check_output(["GetFileInfo", "-a", volume], text=True)
        with DSStore.open(str(volume / ".DS_Store"), "r") as store:
            assert store["."]["bwsp"]["WindowBounds"] == bounds
            alias = Alias.from_bytes(store["."]["icvp"]["backgroundImageAlias"])
            assert alias.volume.posix_path == "/Volumes/Bloodio"
            assert alias.target.posix_path == "/.background/installer.png"
            assert alias.target.cnid == (volume / ".background/installer.png").stat().st_ino
            for name, pos in positions.items():
                assert tuple(store[name]["Iloc"]) == pos
        check_call(["bash", "scripts/check-app.sh", volume / "Bloodio.app"], cwd=root)
    print("Validated Finder layout, volume icon, native app and launch:", arch)


def build():
    app = root / ".build" / arch / "Bloodio.app"
    target = root / "dist" / f"Bloodio-macOS-{arch}.dmg"
    target.parent.mkdir(exist_ok=True)
    check_call(["python3", "scripts/check-branding.py"], cwd=root)
    with TemporaryDirectory(dir=target.parent) as tmp:
        work = Path(tmp)
        writable = work / "staging.dmg"
        image = work / target.name
        check_call(["hdiutil", "create", "-quiet", "-size", "64m", "-fs", "HFS+",
                    "-layout", "NONE", "-volname", "Bloodio", writable])
        with mounted(writable, work / "mount") as volume:
            check_call(["ditto", "--noextattr", "--norsrc", app, volume / "Bloodio.app"])
            (volume / "Applications").symlink_to("/Applications")
            layout(volume)
        check_call(["hdiutil", "convert", "-quiet", writable, "-format", "UDZO", "-o", image])
        identity = os.getenv("BLOODIO_IDENTITY")
        profile = os.getenv("BLOODIO_NOTARY_PROFILE")
        if identity or profile:
            if not (identity and profile):
                raise SystemExit("Developer ID distribution needs both a signing identity and a notary profile.")
            requirement = "anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
            check_call(["codesign", "--verify", "--strict", "-R", requirement, app])
            if run(["codesign", "--timestamp", "--sign", identity, image], capture_output=True).returncode:
                raise SystemExit("Developer ID disk image signing failed.")
            result = run(["xcrun", "notarytool", "submit", image, "--keychain-profile",
                          profile, "--wait", "--output-format", "json"], capture_output=True)
            if result.returncode or json.loads(result.stdout)["status"] != "Accepted":
                raise SystemExit("Apple did not accept the disk image.")
            check_call(["xcrun", "stapler", "staple", image])
            check_call(["xcrun", "stapler", "validate", image])
            check_call(["codesign", "--verify", "--strict", "-R", requirement, image])
        else:
            print("Local distribution: no Developer ID signature or Apple notarization.")
        verify(image)
        image.replace(target)
    print(hashlib.sha256(target.read_bytes()).hexdigest(), target.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", type=Path, help="check an existing image on its native CPU")
    args = parser.parse_args()
    if not __debug__ or arch not in {"arm64", "x86_64"} or platform.system() != "Darwin":
        raise SystemExit("Run with assertions enabled on macOS arm64 or x86_64.")
    if args.verify:
        verify(args.verify.resolve())
    else:
        build()
