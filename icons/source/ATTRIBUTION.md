# Attribution and provenance — ElTo app icons

Thirteen app icons, delivered 1 December 2026. Licence: **GPL-3.0**
(see LICENSE-GPL-3.0.txt).

## Upstream

Eight of the thirteen are built on the **WhiteSur Icon Theme** by vinceliuice
and contributors — https://github.com/vinceliuice/WhiteSur-icon-theme — which
is licensed under GPL-3.0.

Pinned upstream commit: `73d8040da51a9ed74e47c7366e7e9ff437601a5c`
(10 September 2026). The eight files used are shipped unmodified in
`upstream/`, under their real upstream names, and their sha256 are in
`MANIFEST.sha256` (check it with `sha256sum -c MANIFEST.sha256`).
`UPSTREAM-FILES.md` maps each shipped file to its upstream path.
Modified artwork stays under GPL-3.0.

## Which icon comes from which upstream file

| icon       | upstream file (repo path)                          | what is drawn here |
|------------|----------------------------------------------------|--------------------|
| files      | —                                                  | whole icon: `appicons9.files_docs` |
| browser    | `src/apps/scalable/web-browser.svg` (plate colours only) | window glyph: `appicons8.browser_window` |
| editor     | `alternative/apps/scalable/accessories-text-editor.svg` (whole icon) | — |
| store      | —                                                  | whole icon: `appicons9.store_tag` |
| mail       | `alternative/apps/scalable/internet-mail.svg` (whole icon) | — |
| camera     | `alternative/apps/scalable/cheese.svg` (whole icon) | — |
| music      | `src/apps/scalable/gnome-music.svg` (whole icon)   | — |
| photos     | `alternative/apps/scalable/eog.svg` (plate colours only) | print stack: `appicons8.photo_stack` |
| calendar   | `src/apps/scalable/calendar.svg` (whole icon)      | — |
| terminal   | `src/apps/scalable/terminal.svg` (whole icon)      | — |
| settings   | —                                                  | whole icon: `appicons9.settings_sliders` |
| calculator | —                                                  | whole icon: `appicons9.calculator_face` |
| themes     | —                                                  | whole icon: `appicons10.themes_windows` |

"Plate colours only" means the WhiteSur file is rendered once, two pixels of
its plate are sampled to get the gradient, and the interior is then repainted
flat (`appicons8.flat_plate`). Nothing else of that file survives.

## Trail sidebar icons

Ten place icons (home, computer, demo, docs, downloads, pictures, music,
videos, trash, usb) and six tag dots, drawn for ElTo in
`scripts/appicons13.py` (built by `make_sidebar.py`). No WhiteSur, Apple or
other third-party artwork is used or traced; there is no upstream file to credit.
They ship under GPL-3.0 with the rest of the theme.

## Modifications applied to the WhiteSur files

All of them are raster operations in `scripts/appicons6.py` and
`scripts/appicons8.py`, applied to a render of the upstream SVG:

| icon     | operation |
|----------|-----------|
| editor   | HSV tint, no shift (0°, sat 1.00, val 1.00) |
| mail     | HSV tint (-14°, sat 0.78, val 0.97) |
| music    | HSV tint (2°, sat 0.64, val 0.94) |
| calendar | HSV tint (152°, sat 0.90, val 0.98) |
| terminal | HSV tint, no shift (0°, sat 1.00, val 1.00) |
| camera   | hue band 150–210 shifted -14°, sat 0.90, val 0.97, then a cool colour grade (r 0.965, g 0.985, b 1.045) |
| browser  | plate gradient sampled, interior repainted; WhiteSur glyph discarded |
| photos   | plate gradient sampled, interior repainted; WhiteSur glyph discarded |

## Correction to the earlier v9 attribution

The v9 ATTRIBUTION.md named `browser.svg`, `editor.svg`, `mail.svg`,
`music.svg` and `photos.svg` as the upstream files. Those names do not exist in
the upstream tree. The table above was verified by byte comparison against the
pinned commit; the v9 and v10 packages have been rebuilt with this file.

## Fonts

`fonts/IBMPlexSans-Medium.ttf` — IBM Plex Sans,
Copyright © 2017 IBM Corp. with Reserved Font Name "Plex".
Licensed under the SIL Open Font Licence 1.1; the full text is in
`fonts/LICENSE-OFL-1.1.txt`, taken from the upstream project
(https://github.com/IBM/plex). Used only for the "128" on the calculator
screen. It is not part of the
GPL artwork: change the string or the font and the icon still builds.

## Apple

No Apple artwork, glyph or file is included or traced. The set deliberately
avoids the Apple silhouettes: the Finder face, the Safari compass, the App
Store "A", the macOS camera body and the system gear.

## If you redistribute

Keep ATTRIBUTION.md, MANIFEST.sha256, LICENSE-GPL-3.0.txt and the `upstream/`
folder with the icons, and keep the credit line above. GPL-3.0 also requires
the source of the modified artwork to be available: this package is that
source, and the upstream repository URL above is where the unmodified inputs
come from.
