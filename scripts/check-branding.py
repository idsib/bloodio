#!/usr/bin/env python3
"""Verify artwork and ICNS representations without third-party packages."""
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1] / "assets" / "branding"
if not __debug__:
    raise SystemExit("Run with assertions enabled.")
sizes = {"symbol": (1024, 1024), "wordmark": (2664, 400), "logo": (2466, 444),
         "app-icon": (1024, 1024), "avatar": (512, 512), "github": (1280, 640),
         "installer": (1280, 792)}


def check_png(path, size):
    with path.open("rb") as f:
        header = f.read(26)
    assert header[:8] == b"\x89PNG\r\n\x1a\n", path
    assert struct.unpack(">II", header[16:24]) == size, path
    if path.stem in ("logo", "wordmark", "symbol"):
        assert header[25] == 6, "Expected RGBA: " + path.name


def contours(name):
    svg = ET.parse(root / f"{name}.svg").getroot()
    paths = []
    for node in svg.iter():
        assert node.tag.split("}")[-1] in {"svg", "path", "g", "rect"}, name
        for key in ("stroke", "fill"):
            assert node.get(key) in (None, "none", "#DC1F3A", "#000000"), name
        if name in ("symbol", "wordmark", "logo"):
            assert node.get("fill") in (None, "#DC1F3A") and "stroke" not in node.attrib, name
            assert not node.tag.endswith("rect"), name
        if node.get("fill") == "#DC1F3A":
            paths.append(node.attrib["d"])
        assert not any(key in node.attrib for key in ("style", "filter", "opacity", "fill-opacity", "stroke-opacity")), name
        if "transform" in node.attrib:
            assert re.fullmatch(r"translate\([-\d.]+ [-\d.]+\) scale\([\d.]+\)", node.get("transform")), name
    return paths


symbol = contours("symbol")
wordmark = contours("wordmark")
assert len(symbol) == len(wordmark) == 1
assert re.findall("[MmZz]", symbol[0]) == ["M", "Z"] * 4  # fruit, leaf, play cutout and drop
assert wordmark[0].count("M") == 13  # seven letters, five counters and the dot
assert 'src="assets/branding/logo.png"' in (root.parents[1] / "README.md").read_text()
for name, dimensions in sizes.items():
    check_png(root / f"{name}.png", dimensions)
    expected = wordmark if name == "wordmark" else symbol
    if name in ("logo", "github", "installer"):
        expected = symbol + wordmark
    assert contours(name) == expected, name

dpi = subprocess.check_output(["sips", "-g", "dpiHeight", "-g", "dpiWidth", root / "installer.png"], text=True)
assert dpi.count("144.000") == 2, dpi
with tempfile.TemporaryDirectory() as tmp:
    icons = Path(tmp) / "Bloodio.iconset"
    subprocess.run(["iconutil", "-c", "iconset", root / "Bloodio.icns", "-o", icons], check=True)
    for n in (16, 32, 128, 256, 512):
        for scale, suffix in ((1, ""), (2, "@2x")):
            check_png(icons / f"icon_{n}x{n}{suffix}.png", (n * scale, n * scale))
ico = (root.parents[1] / "Core/Bloodio.ico").read_bytes()
assert struct.unpack_from("<HHH", ico) == (0, 1, 7)
for i, size in enumerate((16, 24, 32, 48, 64, 128, 256)):
    w, h, length, start = struct.unpack_from("<BB6xII", ico, 6 + 16 * i)
    assert (w or 256) == (h or 256) == size and start + length <= len(ico)
profiles = root.parent / "profiles"
for i in range(12):
    check_png(profiles / f"{i}.png", (192, 192))
assert len({(profiles / f"{i}.png").read_bytes() for i in range(12)}) == 12
print("Verified 7 SVGs, 7 PNGs, 144 dpi installer, 10 ICNS sizes, 7 ICO sizes and 12 avatars.")
