# ElTo app icons v9

Approved concept set, 1 December 2026. Twelve app icons, ElTo palette,
Big Sur-style depth, no Apple silhouettes.

## Layout

    png/<app>-<size>.png     16, 32, 64, 128, 256, 512, 1024 px
    scalable/<app>.svg       same artwork, 64x64 viewBox, embedded 1024 png
    ATTRIBUTION.md           upstream sources and per-icon provenance
    LICENSE-GPL-3.0.txt      full licence text

## Apps

| key        | app                        | Arabic label |
|------------|----------------------------|--------------|
| files      | file manager               | الملفات      |
| browser    | web browser                | المتصفح      |
| editor     | text editor                | المحرر       |
| store      | software store             | المتجر       |
| mail       | mail                       | البريد       |
| camera     | camera                     | الكاميرا     |
| music      | music player               | الموسيقى     |
| photos     | photos / image viewer      | الصور        |
| calendar   | calendar                   | التقويم      |
| terminal   | terminal                   | الطرفية      |
| settings   | settings                   | الإعدادات    |
| calculator | calculator                 | الحاسبة      |

## Install (hicolor style)

    install -Dm644 png/files-256.png \
        /usr/share/icons/hicolor/256x256/apps/elto-files.png
    install -Dm644 scalable/files.svg \
        /usr/share/icons/hicolor/scalable/apps/elto-files.svg

Repeat per size and per app, then `gtk-update-icon-cache /usr/share/icons/hicolor`.

## Notes

- The PNGs are the master artwork. The SVGs are wrappers that embed the
  1024 px PNG, which is how WhiteSur ships its app icons; there is no
  vector source for the drawn glyphs.
- Icons are drawn edge to edge on a 1024 grid with a 3% transparent margin,
  so no extra padding is needed.
- Licence: GPL-3.0. See ATTRIBUTION.md before redistributing.
