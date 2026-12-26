# Bloodio visual identity

![Bloodio logo on black](../assets/branding/github.png)

The mark is a single closed contour. A long stem bends right from a shallow
cleft. Two asymmetric arcs remove the bite from the upper right. Its open
edge is transparent, so the surrounding surface shows through.

The lowercase letters are original outlines. The bowls share the same
optical overshoot, with extra space between the upright strokes of `d` and
`i`. No font installation or font license is needed. Use **Bloodio** in
prose and the lowercase drawing for the visual signature.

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
`o` counter of clear space around the lockup. Below 100 pt of width, prefer
the symbol. Do not recolor, skew, outline, animate the bite, add effects or
set substitute type over the lettering.

Edit the two master SVGs, then run `python3 scripts/branding.py` on macOS.
It exports the artwork through `sips` and builds ten icon representations
from the vector at their actual sizes using `iconutil`. Inspect 16, 32 and
128 pt icons and both appearances of Finder before changing the silhouette.
