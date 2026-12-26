# Bloodio visual identity

![Bloodio logo on black](../assets/branding/github.png)

The stem widens toward its cut tip and joins the fruit just left of center.
Three unequal curves form the bite. A thin crescent separates the skin from
the exposed flesh, leaving room for one drop of juice inside the silhouette.
Both the stem socket and the cut are negative space. The 256-unit drawing
uses the surrounding black surface for depth.

The [Blood website](https://blood-lang.org/) sets `BLOOD` in Anton 2.116.
Bloodio uses that typeface in lowercase. The five distinct letter outlines
match those in the site's `anton.woff2`. Their horizontal scale is 2.28
times the vertical scale. The letters sit on a 666 × 100 grid with gaps of
7, 8, 6, 6, 9 and 8 units. The tightest pair is `oo`; the two verticals in
`di` need more room. The font's original bowl overshoot and tall `i` dot
survive the conversion to paths. Use **Bloodio** in prose.

| Asset under `assets/branding/` | Use |
| --- | --- |
| `symbol.svg` and `wordmark.svg` | Editable masters, also available as transparent PNGs |
| `logo.svg` and `logo.png` | Horizontal lockup on a plain surface |
| `github.png` | 1280 × 640 social preview and repository banner |
| `avatar.png` | 512 × 512 square profile art |
| `app-icon.svg`, `app-icon.png`, `Bloodio.icns` | Dock, Finder and application bundle |
| `installer.png` | 640 × 396 pt Finder background at 2×, with a drag direction cue |

Use Black Cherry Red `#9E173B` and Pure Black `#000000`. The brand red is
for artwork and accents; use light neutral text for readable labels and
pair selection with shape, text or an accessibility state. Keep at least one
`o` counter of clear space around the lockup. Below 120 pt of width, prefer
the symbol. Do not recolor, skew, outline, animate the bite, add effects or
set substitute type over the lettering.

## Reproduction

Edit `symbol.svg` and run `python3 scripts/branding.py` on macOS.
It exports the artwork through `sips` and builds ten icon representations
from the vector at their actual sizes using `iconutil`. Inspect 16, 32 and
128 pt icons and both appearances of Finder before changing the silhouette.
Run `python3 scripts/check-branding.py` to verify the vector palette, PNG
dimensions, installer resolution and all ten ICNS representations.

The outlined wordmark needs no installed font. To rebuild the paths, use
[Anton-Regular.ttf](https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/anton/Anton-Regular.ttf)
and `fonttools==4.60.1` in a separate Python environment. Run
`python3 scripts/lettering.py /path/to/Anton-Regular.ttf`, then export and
check as above. The converter verifies the font's SHA-256 before reading it.
Anton is © 2020 The Anton Project Authors,
[SIL Open Font License 1.1](licenses/Anton.OFL). The app contains the
finished artwork and license, with no font binary or runtime font dependency.
