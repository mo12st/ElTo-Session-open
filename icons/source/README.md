# ElTo app icons — source package

The preferred form for modification of the thirteen ElTo app icons
(GPL-3.0). Everything needed to rebuild the delivered PNGs and SVGs is here:
the upstream WhiteSur SVGs that the set derives from, the scripts that do the
tinting and the drawing, the palette parameters, and the one font file the
calculator uses.

## Contents

    make_all.py                    rebuilds all 13 icons
    scripts/appicons6.py           WhiteSur raster + HSV tint tables
    scripts/appicons7.py           imported by appicons8; its own art is not in the final set
    scripts/appicons8.py           browser window, photo stack, flat plate, camera pick
    scripts/appicons9.py           files, store, settings, calculator
    scripts/appicons10.py          themes
    scripts/appicons13.py          Trail sidebar icons (10 places + 6 tag dots)
    make_sidebar.py                rebuilds the Trail sidebar icons
    upstream/src/                  WhiteSur src/apps/scalable files used
    upstream/alternative/          WhiteSur alternative/apps/scalable files used
    fonts/IBMPlexSans-Medium.ttf   the "128" on the calculator screen
    fonts/LICENSE-OFL-1.1.txt      IBM Plex licence (SIL OFL 1.1)
    MANIFEST.sha256                sha256 of every input, `sha256sum -c` compatible
    UPSTREAM-FILES.md              which upstream WhiteSur file each input is
    ATTRIBUTION.md                 which icon derives from which upstream file
    LICENSE-GPL-3.0.txt            full licence text

## Verify the inputs

    sha256sum -c MANIFEST.sha256

Every input should print OK. The upstream files' hashes equal the hashes of the
WhiteSur files at the pinned commit named in UPSTREAM-FILES.md.

## Rebuild

    pip install pillow cairosvg
    python3 make_all.py --out out

That writes `out/png/<key>-<size>.png` for 16, 32, 64, 128, 256, 512, 1024 and
`out/scalable/<key>.svg` for all thirteen keys:

    files browser editor store mail camera music photos calendar terminal settings calculator themes

The SVGs are the same wrapper the delivered set uses: a 64x64 viewBox with the
1024 px PNG embedded as base64.

## Does it reproduce the delivery?

Yes. `out/png` came out byte-identical to the delivered files: 91 of 91 PNGs
(13 icons x 7 sizes) and all 13 SVGs. If your build differs, check the Pillow
version first; the LANCZOS downsampling and the HSV tint are Pillow operations.

## How the pipeline works

Each module overrides the one before it, key by key:

    appicons6   WhiteSur SVG -> raster at the target size -> HSV tint
    appicons7   not in the final set (browser globe, calculator and settings
                from v7/cand) — kept because appicons8 imports it
    appicons8   browser, photos, camera; also flat_plate(), which keeps the
                WhiteSur rounded shape but replaces the interior with a clean
                gradient sampled from the WhiteSur plate
    appicons9   files, store, settings, calculator (drawn here)
    appicons10  themes (drawn here)

`appicons9.icon()` sends any key it does not own to `appicons8.icon()`, which
sends what it does not own to `appicons7.icon()`, which falls through to
`appicons6.icon()`.

## Trail sidebar icons

    python3 make_sidebar.py --out out_sidebar

Writes `png/<key>-<size>.png` (16, 20, 24, 32, 48) and `scalable/<key>.svg`
for: home computer demo docs downloads pictures music videos trash usb and
tag-red/orange/yellow/green/blue/purple. Drawn from scratch in
`scripts/appicons13.py` on a 100 unit grid, no upstream artwork. The SVGs are
the same wrapper as the app icons (embedded 512 px PNG); the editable source
is the script. The same artwork is used on light and dark sidebars.

## Parameters

- `scripts/appicons6.py`, `TINT`: per-icon hue shift, saturation and value
  multipliers applied to the WhiteSur raster. `BANDS` holds the per-hue-band
  shifts used by browser.
- `scripts/appicons8.py`, `PICKS`: camera's source file, hue band, saturation
  and value. `flat_plate()` samples the plate gradient from the WhiteSur
  raster at 30% width, 10% and 90% height.
- `scripts/appicons9.py`, `plate(top, bot, S)`: the drawn plates, as hex
  top/bottom pairs. Also the 4x supersampling factor every drawn glyph uses.
- `scripts/appicons13.py`: all colours are hex tuples at the top of each
  function and in `ICONS` / `TAGS`.
- `scripts/appicons10.py`, `themes_windows()`: the themes plate
  (#B5627E to #662A40) and the four swatch colours.

## Notes

- No Apple artwork is used or derived from anywhere in the set.
- The upstream SVGs in `upstream/` are unmodified copies of the WhiteSur files
  at the commit named in MANIFEST.sha256.
