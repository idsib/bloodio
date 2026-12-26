# Bloodio visual identity

![Bloodio logo on black](../assets/branding/github.png)

The cherry hangs slightly to the right of its stem. The stem widens toward
its cut tip; an off-center crescent marks the socket. Three unequal curves
form the bite. Both the socket and the bite are negative space. The outline
fits a 256-unit square and has no separate strokes or texture.

The [Blood website](https://blood-lang.org/) sets its uppercase signature
in Anton. Bloodio takes its heavy stems, tight spacing and compact counters
into a wide lowercase design. The seven letters are drawn directly as paths
on a 666 × 100 grid. Each `o` has a short flat side, a 37-unit counter and
a two-unit baseline overshoot. Six units separate consecutive round letters;
nine separate the straight sides of `d` and `i`. The rectangular dot keeps
the `i` clear at header size. There are no embedded fonts or upstream paths.
Use **Bloodio** in prose and the lowercase artwork in the interface.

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

Edit the two master SVGs, then run `python3 scripts/branding.py` on macOS.
It exports the artwork through `sips` and builds ten icon representations
from the vector at their actual sizes using `iconutil`. Inspect 16, 32 and
128 pt icons and both appearances of Finder before changing the silhouette.
Run `python3 scripts/check-branding.py` to verify the vector palette, PNG
dimensions, installer resolution and all ten ICNS representations.
