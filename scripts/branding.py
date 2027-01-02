#!/usr/bin/env python3
"""Reproduce the two-color artwork and macOS icon."""
from pathlib import Path
from subprocess import run, DEVNULL
from tempfile import TemporaryDirectory
import re
import xml.etree.ElementTree as ET
from PIL import Image

root = Path(__file__).resolve().parents[1] / "assets" / "branding"
red = "#DC1F3A"
black = "#000000"


def master(name):
    svg = (root / f"{name}.svg").read_text()
    paths = re.findall(r"<path [^>]+/>", svg)
    assert len(paths) == 1 and f'fill="{red}"' in paths[0]
    return paths[0]


def art(name, width, height, paths):
    # CoreSVG treats "100%" as 100 points for SVGs opened by sips.
    if name in ("github", "avatar", "installer"):
        paths = f'<rect width="{width}" height="{height}" fill="{black}"/>' + paths
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
           f'viewBox="0 0 {width} {height}" role="img" aria-label="bloodio">\n'
           f'  {paths}\n</svg>\n')
    ET.fromstring(svg)
    assert set(re.findall(r"#[a-fA-F0-9]{6}", svg)) <= {red, black}
    (root / f"{name}.svg").write_text(svg)


def placed(x, y, scale, shape):
    return f'<g transform="translate({x} {y}) scale({scale})">{shape}</g>'


def png(name, width, height, path=None):
    dest = path or root / f"{name}.png"
    run(["sips", "-s", "format", "png", "-z", str(height), str(width),
         root / f"{name}.svg", "--out", dest],
        check=True, stdout=DEVNULL)
    if name in ("symbol", "wordmark", "logo"):
        # Keep red constant even on subpixel edges where CoreSVG rounds RGB to black.
        with Image.open(dest) as rendered:
            mask = rendered.getchannel("A")
        clean = Image.new("RGBA", (width, height), red)
        clean.putalpha(mask)
        clean.save(dest, optimize=True)
        with Image.open(dest) as saved:
            assert saved.getextrema() == ((220, 220), (31, 31), (58, 58), (0, 255)), name
            assert all(saved.getpixel((x, y))[3] == 0 for x in (0, width - 1) for y in (0, height - 1)), name


def mac_icon(path, size, _tile_alpha):
    png("app-icon", size, size, path)


cherry = master("symbol")
letters = master("wordmark")
lockup = placed(-4, 1, 0.57, cherry) + placed(150, 30, 1, letters)
art("logo", 822, 148, lockup)
art("github", 1280, 640, placed(175, 221, 1.13, lockup))
art("avatar", 512, 512, placed(60, 53, 1.58, cherry))
art("installer", 640, 396, placed(188.5, 36, 0.32, lockup) +
    f'<path fill="none" stroke="{red}" stroke-width="3" stroke-linecap="round" '
    'stroke-linejoin="round" d="M286 210H354M339 195L354 210L339 225"/>')
tile = (f'<path fill="{black}" d="M394 100H630C721 100 767 100 816 125'
        'C852 143 881 172 899 208C924 257 924 303 924 394V630'
        'C924 721 924 767 899 816C881 852 852 881 816 899C767 924 721 924 630 924H394'
        'C303 924 257 924 208 899C172 881 143 852 125 816C100 767 100 721 100 630V394'
        'C100 303 100 257 125 208C143 172 172 143 208 125C257 100 303 100 394 100Z"/>')
art("app-icon", 1024, 1024, tile + placed(192, 166, 2.58, cherry))
for name, w, h in [("symbol", 1024, 1024), ("wordmark", 2664, 400), ("logo", 2466, 444),
                   ("github", 1280, 640), ("avatar", 512, 512), ("installer", 1280, 792),
                   ("app-icon", 1024, 1024)]:
    png(name, w, h)
run(["sips", "-s", "dpiHeight", "144", "-s", "dpiWidth", "144", root / "installer.png"],
    check=True, stdout=DEVNULL)

with TemporaryDirectory() as temp:
    icons = Path(temp) / "Bloodio.iconset"
    icons.mkdir()
    with Image.open(root / "app-icon.png") as original:
        alpha = original.getchannel("A")
    for size in (16, 32, 128, 256, 512):
        for scale, suffix in [(1, ""), (2, "@2x")]:
            mac_icon(icons / f"icon_{size}x{size}{suffix}.png", size * scale, alpha)
    run(["iconutil", "-c", "icns", icons, "-o", root / "Bloodio.icns"], check=True)
with Image.open(root / "app-icon.png") as icon:
    icon.convert("RGBA").save(root.parents[1] / "Core/Bloodio.ico", sizes=[(i, i) for i in (16, 24, 32, 48, 64, 128, 256)])
