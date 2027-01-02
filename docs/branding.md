# Bloodio visual identity

![Bloodio](../assets/branding/logo.png)

The bleeding cherry has four closed contours on a 256-unit grid:
the joined fruit and stems, a leaf, a triangular play cutout and a
falling drop. Preserve the even-odd fill and the gap above the drop.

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
| `logo.svg` and `logo.png` | Horizontal signature, transparent 2466 × 444 PNG for light and dark themes |
| `github.png` | 1280 × 640 black-backed social preview |
| `avatar.png` | 512 × 512 square profile art |
| `app-icon.svg`, `app-icon.png`, `Bloodio.icns` | Dock, Finder and application bundle |
| `installer.png` | 640 × 396 pt Finder background at 2×, with a drag direction cue |

Use cherry red `#DC1F3A` and pure black `#000000`. The brand red is
for artwork and accents; use light neutral text for readable labels and
pair selection with shape, text or an accessibility state. Keep at least one
`o` counter of clear space around the lockup. Below 120 pt of width, prefer
the symbol. Do not recolor, skew, outline, add effects or
set substitute type over the lettering. The README uses the transparent
PNG directly, with no background, border or shadow. The macOS ICNS keeps
the plain black tile with no rim highlight or reflection. The cherry and
the outer mask stay unchanged.

The desktop resolves BloodHeroUI's Blood Red preset for each appearance.
`Core/design.blood` supplies the type scale and component states.
`Artwork/main.blood` rasterizes the mark and the selected
[Lucide 0.468.0](https://www.npmjs.com/package/lucide-static/v/0.468.0)
SVGs in `assets/lucide/` at build time. Navigation and Settings have two
palettes. Playback controls use white glyphs. Include the
[Lucide](licenses/Lucide.LICENSE) and [Feather](licenses/Feather.LICENSE)
licenses with the rendered artwork. `Core/Bloodio.ico` lives in the Blood
package so the compiler can embed it in the Windows executable.

For private macOS builds `BLOODIO_UI_FONTS` can point to licensed local
`JetBrainsSans-{Regular,Medium,SemiBold,Bold}.ttf` files. Leave it unset
for public packages. These files are excluded from the repository.

The [profile picker](screenshots/profiles.png) uses twelve circular
192 × 192 RGBA images in `assets/profiles/`. IDs 0–5 retain the squirrels.
IDs 6–11 are original Blender-rendered chibi red foxes with cherries,
oversized heads, different expressions and accessories. Preserve the
numeric filenames because profiles store these IDs.

## Reproduction

Edit `symbol.svg` and run `python3 scripts/branding.py` on macOS with
Pillow installed (tested with 11.3.0). `sips` rasterizes the paths. Pillow
keeps the original edge coverage as the alpha channel and the exact red in
every RGB sample in the three transparent exports. It checks the saved
pixels and builds ten icon representations from the vector at their
actual sizes using `iconutil`. Inspect 16, 32 and
128 pt icons and both appearances of Finder before changing the silhouette.
Run `python3 scripts/check-branding.py` to verify the vector palette, PNG
dimensions, installer resolution, ten ICNS and seven ICO sizes and twelve avatars.

The outlined wordmark needs no installed font. To rebuild the paths, use
[Anton-Regular.ttf](https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/anton/Anton-Regular.ttf)
and `fonttools==4.60.1` in a separate Python environment. Run
`python3 scripts/lettering.py /path/to/Anton-Regular.ttf`, then export and
check as above. The converter verifies the font's SHA-256 before reading it.
Anton is © 2020 The Anton Project Authors,
[SIL Open Font License 1.1](licenses/Anton.OFL). The app contains the
finished artwork and license, with no font binary or runtime font dependency.
