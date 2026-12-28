"""Verify first launch against a synthetic 0.2.0 Mac preferences domain."""
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile


with tempfile.TemporaryDirectory() as home:
    root = Path(home)
    old = root / "Library/Preferences/io.github.idsib.bloodio.plist"
    old.parent.mkdir(parents=True)
    new = root / "Library/Application Support/Bloodio/preferences.json"
    record = dict(id="tt11", type="movie", name="Sample", position=50, duration=80, saved=True)
    profile = dict(name="Fixture", records=[record], trakt=True, tracks={})
    data = json.dumps(dict(selected=0, profiles=[profile])).encode()
    original = plistlib.dumps({"profiles.v1": data}, fmt=plistlib.FMT_BINARY)
    old.write_bytes(original)

    def launch():
        subprocess.run([".build/desktop/Bloodio", "--headless-render", root / "frame.png", "--frames", "8"],
                       env=dict(os.environ, HOME=home, CFFIXED_USER_HOME=home), check=True, timeout=30)
        assert old.read_bytes() == original

    launch()
    imported = json.loads(new.read_bytes())["profiles"][0]
    assert imported["name"] == "Fixture" and not imported.get("account")
    assert imported["records"][0]["position"] == 50 and imported["records"][0]["saved"]
    new.write_bytes(b"invalid")
    launch()
    assert new.read_bytes() == b"invalid"
    print("Verified isolated profile migration and preservation of unreadable preferences.")
