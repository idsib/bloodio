# Bloodio visual identity

![Bloodio](../assets/branding/logo.png)

The cherry has two closed contours on a 256-unit grid. The first draws
the curved stem, both shoulders and the fruit as one solid silhouette.
The stem meets the cleft just left of center. The base tapers to a soft
point just right of center. Three arcs cut into the right edge to form
the bite. The second contour is a single 24-unit-wide drop inside it.
Keep the fruit solid, with no internal cuts, shading or highlights.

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
| `logo.svg` and `logo.png` | Horizontal signature, transparent 2466 × 444 PNG for GitHub light and dark themes and AppKit |
| `github.png` | 1280 × 640 black-backed social preview |
| `avatar.png` | 512 × 512 square profile art |
| `app-icon.svg`, `app-icon.png`, `Bloodio.icns` | Dock, Finder and application bundle |
| `installer.png` | 640 × 396 pt Finder background at 2×, with a drag direction cue |

Use cherry red `#DC1F3A` and pure black `#000000`. The brand red is
for artwork and accents; use light neutral text for readable labels and
pair selection with shape, text or an accessibility state. Keep at least one
`o` counter of clear space around the lockup. Below 120 pt of width, prefer
the symbol. Do not recolor, skew, outline, animate the bite, add effects or
set substitute type over the lettering. The README uses the transparent
PNG directly, with no background, border or shadow.

The macOS interface resolves BloodHeroUI's Blood Red preset for each
appearance, using the same accent in both. `Core/design.blood` supplies
the type scale and component states. AppKit draws the Lucide symbols
from the pinned package and exposes accessibility labels and selection.
Keep the brand artwork independent of the interface theme.

## Reproduction

Edit `symbol.svg` and run `python3 scripts/branding.py` on macOS with
Pillow installed (tested with 11.3.0). `sips` rasterizes the paths. Pillow
keeps the original edge coverage as the alpha channel and the exact red in
every RGB sample in the three transparent exports. It checks the saved
pixels and builds ten icon representations from the vector at their
actual sizes using `iconutil`. Inspect 16, 32 and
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
