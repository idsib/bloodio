#!/usr/bin/env python3
"""Rebuild the wordmark from the exact Anton 2.116 outlines used by Blood."""
from hashlib import sha256
from pathlib import Path
import sys

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

source = Path(sys.argv[1])
if sha256(source.read_bytes()).hexdigest() != "a4ba3a92350ebb031da0cb47630ac49eb265082ca1bc0450442f4a83ab947cab":
    raise SystemExit("Expected the pinned Anton-Regular.ttf. See docs/branding.md.")
font = TTFont(source)
glyphs = font.getGlyphSet()
letters = [font.getBestCmap()[ord(c)] for c in "bloodio"]
gaps = [7, 8, 6, 6, 9, 8, 0]
widths = [font["glyf"][g].xMax - font["glyf"][g].xMin for g in letters]
sx = (666 - sum(gaps)) / sum(widths)
sy = 100 / (1890 + 16)
pen = SVGPathPen(glyphs, ntos=lambda n: f"{round(n, 2):g}")
x = 0
for letter, width, gap in zip(letters, widths, gaps):
    offset = x - sx * font["glyf"][letter].xMin
    glyphs[letter].draw(TransformPen(pen, (sx, 0, 0, -sy, offset, 1890 * sy)))
    x += width * sx + gap
wordmark = Path(__file__).resolve().parents[1] / "assets/branding/wordmark.svg"
wordmark.write_text(
    '<svg xmlns="http://www.w3.org/2000/svg" width="2664" height="400" '
    'viewBox="0 0 666 100" role="img" aria-label="bloodio">\n'
    f'  <path fill="#9E173B" fill-rule="evenodd" d="{pen.getCommands()}"/>\n</svg>\n'
)
