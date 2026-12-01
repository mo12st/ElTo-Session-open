# Which upstream file each input in `upstream/` is

Upstream: **WhiteSur Icon Theme**, vinceliuice and contributors —
https://github.com/vinceliuice/WhiteSur-icon-theme
Pinned commit: `73d8040da51a9ed74e47c7366e7e9ff437601a5c` (10 September 2026).

Every file below is an unmodified copy of the upstream file at that commit.
The sha256 of the local copy is in `MANIFEST.sha256`; it equals the sha256 of
the upstream file.

| local file                                   | upstream path                                  | used for |
|----------------------------------------------|------------------------------------------------|----------|
| `upstream/src/web-browser.svg`               | `src/apps/scalable/web-browser.svg`            | browser (plate colours only) |
| `upstream/src/gnome-music.svg`               | `src/apps/scalable/gnome-music.svg`            | music |
| `upstream/src/calendar.svg`                  | `src/apps/scalable/calendar.svg`               | calendar |
| `upstream/src/terminal.svg`                  | `src/apps/scalable/terminal.svg`               | terminal |
| `upstream/alternative/eog.svg`               | `alternative/apps/scalable/eog.svg`            | photos (plate colours only) |
| `upstream/alternative/accessories-text-editor.svg` | `alternative/apps/scalable/accessories-text-editor.svg` | editor |
| `upstream/alternative/internet-mail.svg`     | `alternative/apps/scalable/internet-mail.svg`  | mail |
| `upstream/alternative/cheese.svg`            | `alternative/apps/scalable/cheese.svg`         | camera |

To re-fetch one:

    curl -O https://raw.githubusercontent.com/vinceliuice/WhiteSur-icon-theme/73d8040da51a9ed74e47c7366e7e9ff437601a5c/src/apps/scalable/gnome-music.svg

## Not from upstream

`files`, `store`, `settings`, `calculator` and `themes` are drawn entirely in
`scripts/appicons9.py` and `scripts/appicons10.py`. `browser` and `photos`
use an upstream plate only for its two sampled gradient colours; the glyphs
are drawn in `scripts/appicons8.py`.
