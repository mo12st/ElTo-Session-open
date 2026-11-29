# Third-party licenses

## Lucide icons (icons/lucide/)
Icons: wifi, volume-2, moon, bell-off, sun, play, pause, skip-back, skip-forward, folder, terminal, globe, notebook-pen, image, mail, panel-top, chevron-down. The stroke color was changed from `currentColor` to white so the shell can tint them with theme colors.

ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

Source: https://lucide.dev (https://github.com/lucide-icons/lucide)

## Lucide icons on the lock screen (lock/assets/icons/)
moon, rotate-cw, power, skip-back, skip-forward, play, pause, music. Same ISC license as above. Stroke color changed from `currentColor` to ink (#283a32) and cream (#f6f1e4) variants.

## GNOME app icons (icons/dock/gnome/) - TEMPORARY

A temporary set, added so the dock can be judged with real GNOME artwork. Each file is the official app icon
of a GNOME project, downloaded from that project's own repository and vendored unmodified. Nothing here was
redrawn. To go back to the Lucide glyphs, set `"glyphDir": "lucide"` (and `"glyphTint": true`) in the `dock`
section of `themes/soft-paper/theme.json`, or delete both keys.

| file | app | original file | source | license |
| --- | --- | --- | --- | --- |
| folder.svg | Files (Nautilus) | org.gnome.Nautilus.svg | github.com/GNOME/nautilus `data/icons/hicolor/scalable/apps/` | CC BY-SA 4.0 declared in the file; repository GPL-3.0 |
| terminal.svg | Console | org.gnome.Console.svg | github.com/GNOME/console `data/` | GPL-3.0 (repository); no license declared in the file |
| globe.svg | Web (Epiphany) | org.gnome.Epiphany.svg | github.com/GNOME/epiphany `data/icons/hicolor/scalable/apps/` | GPL-3.0 (repository); no license declared in the file |
| notebook-pen.svg | Text Editor | org.gnome.TextEditor.svg | github.com/GNOME/gnome-text-editor `data/icons/` | GPL-3.0 (repository); no license declared in the file |
| image.svg | Image Viewer (Loupe) | org.gnome.Loupe.svg | github.com/GNOME/loupe `data/icons/hicolor/scalable/apps/` | GPL-3.0 (repository); no license declared in the file |
| mail.svg | Mail (Geary) | org.gnome.Geary.svg | gitlab.gnome.org/GNOME/geary `icons/hicolor/scalable/apps/` | LGPL-2.1 (repository COPYING); no license declared in the file |
| palette.svg | Palette | org.gnome.design.Palette.svg | gitlab.gnome.org/World/design/palette `data/` | CC BY-SA 4.0 declared in the file; repository GPL-3.0 |
| settings.svg | Settings | org.gnome.Settings.svg | github.com/GNOME/gnome-control-center `data/icons/hicolor/scalable/apps/` | GPL-2.0 (repository); no license declared in the file |
| clock.svg | Clocks | org.gnome.clocks.svg | github.com/GNOME/gnome-clocks `data/icons/hicolor/scalable/apps/` | CC BY-SA 4.0 declared in the file; repository GPL-2.0 |
| window.svg | Windows (legacy) | preferences-system-windows.svg | github.com/GNOME/adwaita-icon-theme, tag `GNOME_ICON_THEME_3_0_0`, `src/` | LGPL-3.0 or CC BY-SA 3.0 (adwaita COPYING) |

Three of the ten ship as 512 px PNGs (`image.png`, `globe.png`, `mail.png`), rasterised from the unmodified
SVGs because Qt's SVG renderer cannot draw their masks and filters. The SVGs stay in the tree as their
source; see icons/dock/gnome/NOTICE.md.

Attribution: the GNOME Project. Adwaita's COPYING says naming "GNOME Project" is enough
(https://github.com/GNOME/adwaita-icon-theme/blob/master/COPYING); three of the files also name the
GNOME Design Team as author in their own metadata.

The full licence texts ship with the icons, in `icons/dock/gnome/LICENSES/`: GPL-3.0, GPL-2.0, LGPL-2.1,
LGPL-3.0, CC BY-SA 4.0 and CC BY-SA 3.0. Per-file provenance, the upstream licence file that was read for
each icon, and the licence chosen for it are in `icons/dock/gnome/NOTICE.md`.

These files stay under their own licences. The repository LICENSE does not apply to them and cannot narrow
them. All seven dock slots are wired: `folder`, `terminal`, `globe` (Epiphany), `notebook-pen`, `image`,
`mail` (Geary) and `palette`. `settings`, `clock` and `window` are vendored because they are part of the set
but the dock has no slot for them. `window.svg` is the 2008 Adwaita file: the artwork is untouched, the root `width`/`height` were set to
128 and a `viewBox` around the largest of the four size variants it contains was added, because the original
canvas holds four sizes stacked and would draw them all.

## KDE Dolphin (adapted in elto-files/Trail)

Trail (elto-files/) adapts code from KDE Dolphin (https://invent.kde.org/system/dolphin, fetched commit d7dc02ad210c342402407bdb26955ce4ea4647dd), licensed GPL-2.0-or-later per its file headers. elto-files/ is distributed under GPL-3.0-or-later; see elto-files/LICENSE and elto-files/NOTICE for the adapted files and their copyright holders.

## ElTo Discovery (app store)

App store UI: KDE Discover (https://apps.kde.org/discover/), LGPL-2.0-or-later. Backend: Flatpak (LGPL-2.1-or-later). Catalog: Flathub, restricted to the verified_floss subset (verified free/open-source apps only). App names, icons and screenshots belong to their respective projects and are shown only to identify the apps.

## Waybar

Used unmodified as the default taskbar/status bar (distro package `waybar`, installed from the Arch repositories; not bundled). Project: https://github.com/Alexays/Waybar . License: MIT, Copyright (c) 2018 Alexis Rouillard.

## Welcome apps step: app icons

Each icon in `welcome/app-icons/<pkg>.png` (128px) was extracted from the app's own official Arch package (geo.mirror.pkgbuild.com), via the `Icon=` field of the package's .desktop file, SVGs rasterized at 128px, unmodified otherwise. Name and logo remain trademarks of the project; shown only to identify the app.

- Firefox: icon from Arch package `firefox` 161.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/firefox.svg`, license MPL-2.0.
- Chromium: icon from Arch package `chromium` 158.0.8127.88-2 (extra), file `usr/share/icons/hicolor/256x256/apps/chromium.png`, license BSD-3-Clause.
- Falkon: icon from Arch package `falkon` 26.08.3-2 (extra), file `usr/share/icons/hicolor/scalable/apps/falkon.svg`, license GPL-2.0-or-later.
- qutebrowser: icon from Arch package `qutebrowser` 3.7.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/qutebrowser.svg`, license GPL-3.0-only.
- GNOME Web: icon from Arch package `epiphany` 51.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.Epiphany.svg`, license GPL-3.0-or-later.
- Thunderbird: icon from Arch package `thunderbird` 160.0-1 (extra), file `usr/share/icons/hicolor/256x256/apps/org.mozilla.Thunderbird.png`, license GPL-2.0-only AND LGPL-2.1-only AND MPL-2.0.
- Signal: icon from Arch package `signal-desktop` 8.36.0-1 (extra), file `usr/share/icons/hicolor/1024x1024/apps/signal-desktop.png`, license AGPL-3.0-only.
- Element: icon from Arch package `element-desktop` 1.12.25-1 (extra), file `usr/share/icons/hicolor/scalable/apps/io.element.Element.svg`, license Apache.
- Telegram: icon from Arch package `telegram-desktop` 7.4.7-1 (extra), file `usr/share/icons/hicolor/512x512/apps/org.telegram.desktop.png`, license GPL-3.0-or-later WITH OpenSSL-exception.
- Evolution: icon from Arch package `evolution` 3.62.2-1 (extra), file `usr/share/icons/hicolor/scalable/apps/evolution.svg`, license LGPL-2.1-or-later AND LicenseRef-OpenLDAP-Public-License.
- Fractal: icon from Arch package `fractal` 14.3-2 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.Fractal.svg`, license GPL-3.0-only.
- Dino: icon from Arch package `dino` 0.5.1-3 (extra), file `usr/share/icons/hicolor/scalable/apps/im.dino.Dino.svg`, license GPL-3.0-only.
- Konversation: icon from Arch package `konversation` 26.08.3-1 (extra), file `usr/share/icons/hicolor/128x128/apps/konversation.png`, license GPL-2.0-or-later.
- Calligra: icon from Arch package `calligra` 26.08.3-3 (extra), file `usr/share/icons/hicolor/scalable/apps/org.kde.calligra.words.svg`, license GPL-2.0-only.
- Xournal++: icon from Arch package `xournalpp` 1.3.8-1 (extra), file `usr/share/icons/hicolor/scalable/apps/com.github.xournalpp.xournalpp.svg`, license GPL-2.0-or-later.
- FocusWriter: icon from Arch package `focuswriter` 1.9.1-1 (extra), file `usr/share/icons/hicolor/scalable/apps/focuswriter.svg`, license GPL-3.0-or-later.
- ghostwriter: icon from Arch package `ghostwriter` 26.08.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/ghostwriter.svg`, license GPL-2.0-or-later.
- VLC: icon from Arch package `vlc` 3.0.24-4 (extra), file `usr/share/icons/hicolor/256x256/apps/vlc.png`, license GPL-2.0-or-later AND LGPL-2.1-or-later.
- mpv: icon from Arch package `mpv` 1:0.42.0-3 (extra), file `usr/share/icons/hicolor/scalable/apps/mpv.svg`, license GPL-2.0-or-later AND LGPL-2.1-or-later.
- Haruna: icon from Arch package `haruna` 1.9.1-1 (extra), file `usr/share/icons/hicolor/scalable/apps/haruna.svg`, license GPL-3.0-or-later.
- Elisa: icon from Arch package `elisa` 26.08.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/elisa.svg`, license LGPL-2.0-or-later.
- Audacity: icon from Arch package `audacity` 1:3.7.9-1 (extra), file `usr/share/icons/hicolor/scalable/apps/audacity.svg`, license GPL-3.0-or-later.
- Kdenlive: icon from Arch package `kdenlive` 26.08.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/kdenlive.svg`, license GPL-2.0-or-later.
- OBS Studio: icon from Arch package `obs-studio` 33.0.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/com.obsproject.Studio.svg`, license GPL-2.0-only.
- Strawberry: icon from Arch package `strawberry` 1.2.31-2 (extra), file `usr/share/icons/hicolor/128x128/apps/strawberry.png`, license GPL-3.0-or-later.
- Celluloid: icon from Arch package `celluloid` 0.30-2 (extra), file `usr/share/icons/hicolor/scalable/apps/io.github.celluloid_player.Celluloid.svg`, license GPL-3.0-or-later.
- Rhythmbox: icon from Arch package `rhythmbox` 3.5.1-1 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.Rhythmbox3.svg`, license GPL-2.0-or-later.
- Shotcut: icon from Arch package `shotcut` 26.11.15-1 (extra), file `usr/share/icons/hicolor/128x128/apps/org.shotcut.Shotcut.png`, license GPL3.
- HandBrake: icon from Arch package `handbrake` 1.11.2-1 (extra), file `usr/share/icons/hicolor/scalable/apps/fr.handbrake.ghb.svg`, license GPL-2.0-only.
- Easy Effects: icon from Arch package `easyeffects` 8.3.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/com.github.wwmm.easyeffects.svg`, license GPL-3.0-only.
- GIMP: icon from Arch package `gimp` 3.2.8-2 (extra), file `usr/share/icons/hicolor/scalable/apps/gimp.svg`, license GPL-3.0-or-later.
- Krita: icon from Arch package `krita` 6.0.5-1 (extra), file `usr/share/icons/hicolor/1024x1024/apps/krita.png`, license GPL3.
- Inkscape: icon from Arch package `inkscape` 1.4.4-8 (extra), file `usr/share/icons/hicolor/scalable/apps/org.inkscape.Inkscape.svg`, license GPL AND LGPL.
- Blender: icon from Arch package `blender` 17:5.3.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/blender.svg`, license Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.1-or-later AND MIT AND MPL-2.0 AND Zlib.
- darktable: icon from Arch package `darktable` 2:5.6.2-2 (extra), file `usr/share/icons/hicolor/scalable/apps/darktable.svg`, license GPL-3.0-or-later.
- RawTherapee: icon from Arch package `rawtherapee` 1:5.13-2 (extra), file `usr/share/icons/hicolor/scalable/apps/rawtherapee.svg`, license GPL-3.0-or-later.
- Pinta: icon from Arch package `pinta` 3.1.2-2 (extra), file `usr/share/icons/hicolor/scalable/apps/com.github.PintaProject.Pinta.svg`, license MIT.
- digiKam: icon from Arch package `digikam` 9.1.0-9 (extra), file `usr/share/icons/hicolor/256x256/apps/digikam.png`, license GPL-2.0-or-later.
- Code (OSS build): icon from Arch package `code` 1.138.0-2 (extra), file `usr/share/pixmaps/com.visualstudio.code.oss.png`, license MIT.
- KDevelop: icon from Arch package `kdevelop` 26.08.3-1 (extra), file `usr/share/icons/hicolor/scalable/apps/kdevelop.svg`, license GPL-2.0-or-later.
- Neovim: icon from Arch package `neovim` 0.12.6-1 (extra), file `usr/share/icons/hicolor/128x128/apps/nvim.png`, license Apache-2.0 AND LicenseRef-vim.
- Geany: icon from Arch package `geany` 2.1-2 (extra), file `usr/share/icons/hicolor/scalable/apps/geany.svg`, license GPL.
- Godot: icon from Arch package `godot` 4.7.2-2 (extra), file `usr/share/icons/hicolor/scalable/apps/godot.svg`, license MIT.
- GNOME Builder: icon from Arch package `gnome-builder` 50.0-3 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.Builder.svg`, license GPL-3.0-or-later.
- Emacs: icon from Arch package `emacs` 31.1-2 (extra), file `usr/share/icons/hicolor/scalable/apps/emacs.svg`, license GPL-3.0-or-later.
- micro: icon from Arch package `micro` 2.0.15-3 (extra), file `usr/share/icons/hicolor/scalable/apps/micro.svg`, license MIT.
- Zed: icon from Arch package `zed` 1.30.2-1 (extra), file `usr/share/icons/hicolor/512x512/apps/zed.png`, license AGPL-3.0-or-later AND Apache-2.0 AND GPL-3.0-or-later.
- KeePassXC: icon from Arch package `keepassxc` 2.8.0-4 (extra), file `usr/share/icons/hicolor/scalable/apps/keepassxc.svg`, license GPL-2.0-only OR GPL-3.0-only OR LGPL-2.1-only.
- Flameshot: icon from Arch package `flameshot` 15.0.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/org.flameshot.Flameshot.svg`, license GPL-3.0-or-later.
- Ark: icon from Arch package `ark` 26.08.3-1 (extra), file `usr/share/icons/hicolor/128x128/apps/ark.png`, license GPL-2.0-or-later.
- Boxes: icon from Arch package `gnome-boxes` 50.1-1 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.Boxes.svg`, license LGPL-2.0-or-later.
- GParted: icon from Arch package `gparted` 1.8.1-2 (extra), file `usr/share/icons/hicolor/scalable/apps/gparted.svg`, license GFDL-1.2-or-later AND GPL-2.0-or-later.
- Timeshift: icon from Arch package `timeshift` 26.11.2-1 (extra), file `usr/share/icons/hicolor/128x128/apps/timeshift.png`, license GPL-2.0-or-later.
- Disk Usage Analyzer: icon from Arch package `baobab` 50.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.baobab.svg`, license GPL-2.0-or-later.
- Document Scanner: icon from Arch package `simple-scan` 50.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/org.gnome.SimpleScan.svg`, license GPL-3.0-or-later.
- PDF Arranger: icon from Arch package `pdfarranger` 1.14.0-1 (extra), file `usr/share/icons/hicolor/scalable/apps/com.github.jeromerobert.pdfarranger.svg`, license GPL-3.0-or-later.
- SuperTuxKart: icon from Arch package `supertuxkart` 1.5-2 (extra), file `usr/share/icons/hicolor/1024x1024/apps/supertuxkart.png`, license GPL-3.0-or-later.
- 0 A.D.: icon from Arch package `0ad` 0.28.0-3 (extra), file `usr/share/pixmaps/0ad.png`, license GPL-2.0-or-later.
- Luanti: icon from Arch package `luanti` 5.17.0-3 (extra), file `usr/share/icons/hicolor/scalable/apps/luanti.svg`, license LGPL-2.1-or-later.
- Lutris: icon from Arch package `lutris` 0.5.23-1 (extra), file `usr/share/icons/hicolor/scalable/apps/net.lutris.Lutris.svg`, license GPL-3.0-only.
- Battle for Wesnoth: icon from Arch package `wesnoth` 1:1.18.8-3 (extra), file `usr/share/icons/hicolor/512x512/apps/wesnoth-icon.png`, license GPL.
- SuperTux: icon from Arch package `supertux` 0.7.0.1-1 (extra), file `usr/share/icons/hicolor/scalable/apps/supertux2.svg`, license GPL-3.0-only.
- RetroArch: icon from Arch package `retroarch` 1.22.2-6 (extra), file `usr/share/pixmaps/com.libretro.RetroArch.svg`, license GPL-3.0-only.
- PPSSPP: icon from Arch package `ppsspp` 1.20.4-4 (extra), file `usr/share/icons/hicolor/scalable/apps/ppsspp.svg`, license GPL-2.0-or-later.
- Dolphin: icon from Arch package `dolphin-emu` 1:2609-1 (extra), file `usr/share/icons/hicolor/scalable/apps/dolphin-emu.svg`, license GPL-2.0-or-later.
- KPatience: icon from Arch package `kpat` 26.08.3-1 (extra), file `usr/share/icons/hicolor/256x256/apps/kpat.png`, license GPL-2.0-or-later AND LGPL-2.0-or-later.
- GCompris: icon from Arch package `gcompris-qt` 26.2-2 (extra), file `usr/share/icons/hicolor/scalable/apps/gcompris-qt.svg`, license AGPL-3.0-only.
- Stellarium: icon from Arch package `stellarium` 26.3-2 (extra), file `usr/share/icons/hicolor/512x512/apps/stellarium.png`, license GPL-2.0-or-later.

No icon shipped for: LibreOffice, Syncthing, Marble (see welcome/VERIFICATION.md).
