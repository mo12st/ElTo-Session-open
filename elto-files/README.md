# Trail (v1)

ElTo file browser and the "This computer" page, built from the approved design image as a Quickshell window. Trail is free software under the GNU GPL (see LICENSE and NOTICE); some parts are adapted from KDE Dolphin under its GPL terms.

Run: `quickshell -p elto-files/trail.qml` (one Trail window; "This computer" is a page in its sidebar, like Explorer). `TRAIL_START=computer` opens on that page; `TRAIL_START=/some/folder` opens Trail there. Launchers: `trail.desktop`, `trail-computer.desktop`.

Scope: browse folders, open files with gio open, sidebar (This computer, Home, Documents, Downloads, Pictures, Trash), breadcrumb, back/forward (also Backspace, Alt+Left/Right), "This computer" with folder shortcuts (item counts) and drive cards (usage bar, percent, Eject for USB drives).

Toolbar: soft worlds get icon buttons in the nav row, band worlds a labelled operations strip (New, Cut, Copy, Paste, Delete, Rename), enabled from the current selection and clipboard. New is a dropdown (Folder or Text File), like Explorer's New menu. Original line-art icons (cut, copy, paste, folder-new, menu) in all three icon weights.

Menu button: the three-line glyph at the right end of the tab row in soft worlds, and a labelled Menu button in the band toolbar. It holds Sort by, View and Settings (hidden files, file name extensions) in submenus, the way Dolphin's own menu button does; the separate Sort and View buttons stay where they are.

Icon size slider: a Dolphin-style zoom slider at the right end of the tab row in every world (left of the menu button in soft worlds). Drag or click to scale folder and file icons from 60% to 200%, snapping to 10% steps, with a hover tooltip that shows the percentage. The zoom is kept per tab and scales every icon-bearing view (icons, tiles, cards, list, details, wide details, content) with its row heights and label offsets; the text-only ls and names views are unaffected.

Sort and view options (Windows Folder Options style): a Sort menu (name, date modified, type, size, ascending/descending, plus Group by name/date/type/size with Windows' date buckets like Today and Last week) and a View menu (Tiles/Details/Icons, hidden files, file name extensions) on the toolbar of every world. Options are kept per tab, like Dolphin's per-view properties; choosing a group also sorts by that key, as Windows does. Group headers draw in the row-based views (details, content, ls, names); grid-style views stay ungrouped. Hidden files and sort use the folder model; the extensions toggle only changes how names display.

Ctrl+L jumps to the address: it focuses the address bar on band worlds and opens a "Go to folder" prompt on soft worlds, like Explorer's address shortcut. The background menu has Open Terminal Here, which starts foot (the session terminal) in the current folder, with xdg-terminal-exec and xterm as fallbacks.

Trash: inside the Trash folder an entry's menu has Restore, which moves it back to its recorded original path (never overwriting, freedesktop trashinfo), and the background menu has Empty Trash with a confirm that says plainly there is no undo. Round trip verified live: trash, list, restore, re-trash, empty.

Keyboard shortcuts (matching Dolphin and Explorer where they agree; menus show the same keys, and the icon buttons show them as hover tooltips):

| Key | Action |
| --- | --- |
| Backspace, Alt+Left / Alt+Right | Back / forward |
| Alt+Up / Alt+Home | Up one folder / Home |
| Enter | Open the selected entry |
| Ctrl+T / Ctrl+W | New tab / close tab (Ctrl+Tab, Ctrl+Shift+Tab cycle) |
| Ctrl+C / Ctrl+X / Ctrl+V | Copy / cut / paste |
| F2 | Rename |
| Delete | Move to Trash (with a confirm; no permanent delete) |
| Ctrl+Shift+N | New folder |
| Ctrl+A | Select all (plain click picks one, Ctrl+click toggles, Shift+click ranges; copy, cut, trash and compress work on the set) |
| Ctrl+F | Search this folder |
| Ctrl+L | Go to address (address bar on band worlds, prompt on soft worlds) |
| Ctrl+H | Show or hide hidden files |
| F5 | Refresh |
| Ctrl+Z | Undo the last copy, move, rename, new folder/file or trash (undo of a copy or new item moves it to the Trash; nothing is ever deleted permanently) |
| Alt+Enter | Properties (kind, size, modified, location) |
| Escape | Close menus and dialogs |

Not assigned, deliberately: Shift+Delete (Trail never deletes permanently), Ctrl+Y (no redo stack yet), F3 (no split view yet), Ctrl+N (one window per launch). No rubber-band selection yet; Ctrl+click and Shift+click cover it.

File operations: right-click an entry (or select and use the keyboard) for Open, Cut (Ctrl+X), Copy (Ctrl+C), Paste (Ctrl+V), Rename (F2, base name preselected like Dolphin's inline rename), Move to Trash (Delete, with a confirm; Trash only, no permanent delete) and Properties (Alt+Enter). Right-click the background (or Ctrl+Shift+N) for New Folder, Paste and Refresh. Operations run through gio (trash, copy, move, mkdir) in `trail-helper.py ops`; pasted or created names that collide get a unique "name (2)" suffix, and a cut entry is shown dimmed until the paste (a clipboard model adapted from KDE Dolphin, see NOTICE). Errors and results show as a toast.

Tabs: Ctrl+T opens a tab on the current folder, Ctrl+W closes it (the last tab stays), Ctrl+Tab and Ctrl+Shift+Tab cycle. Middle-click a folder or use its menu's "Open in New Tab". Each tab keeps its own path, history, back/forward and view mode.

Search: Ctrl+F or the "Search this folder" field (in the toolbar on band worlds) runs a recursive name search in the current folder (`trail-helper.py search`, hidden files skipped, capped at 200 matches). Results list the name and containing folder; Enter or a double click opens a result, Esc clears the search. Typing letters while the folder view has focus jumps to the next matching entry, wrapping around (typeahead adapted from KDE Dolphin's KItemListKeyboardSearchManager, see NOTICE).

Archives: double-click a zip, tar.*, 7z or rar file to browse it inside Trail like a folder (path `archive:FILE!/inner/dir`). Inner folders are synthesised from entry paths like Ark's folder view; zip/tar.* are read with python's zipfile/tarfile, 7z/rar with libarchive's bsdtar (names only). Extraction and opening files from inside an archive come next.


Open with: a file's menu has Open with — the apps registered for its type in the xdg registry (mimeapps.list defaults/added/removed over mimeinfo.cache, in spec precedence order), with the current default marked. Picking an app opens the file with it once (gio launch on its desktop file). "Choose another app..." shows the same list with an "Always use this app for this file type" checkbox; checking it writes the default through xdg-mime into ~/.config/mimeapps.list, the same write the Settings default-apps page makes, so the two can never disagree.

Archive extraction: an archive's menu has Extract Here and Extract To...; a file inside an open archive opens with a double click (extracted to the cache dir, then gio open). Ark's single-folder rule is ported from kerfuffle/jobs.cpp (BSD-2-Clause, see NOTICE): a multi-top-level archive extracts into a fresh folder named after it; names never silently overwrite. Compression: an entry's menu has Compress... — pick the format (zip, tar.gz, tar.xz, 7z) and, for zip and 7z, an optional password (7z archives get header encryption, Ark's default). zip/tar.* are written by python, zip-with-password and 7z by the 7z tool, matching Ark's own backend choices. Password-protected archives ask for their password when Trail needs it: a header-encrypted 7z asks before it even lists, an encrypted zip asks on first extract, and a wrong password asks again. Passwords pass to 7z/bsdtar as command-line arguments (visible in the process list while the command runs, same as Ark's own plugins).

This computer follows the Windows arrangement: user folders (from XDG user-dirs.dirs, falling back to the usual names), then drives grouped with section headers, capacity bars and original drive art per world. Unmounted volumes show dimmed as "Not mounted" and a click mounts them through udisksctl, like Explorer spinning up a removable drive. A drive's right-click menu has Open, Mount, Eject and Properties; the Properties dialog shows type, device, mount point and used/free/available with a bar. No Format command, deliberately.

Not yet: network.

`trail-helper.py` reads drives (lsblk + disk usage) and folder item counts as JSON and ejects with udisksctl. Windows are decorated by KWin (Aurorae theme), like the Welcome app. Theme: `themes/soft-paper` plus the user overlay.

Verification so far: layout render with stubbed Quickshell types in a Qt 6 offscreen run (software renderer: tinted icons do not draw there). Real run under Quickshell and KWin is for the VM.

## Theming

Trail has no styling of its own. Every colour, radius and font comes from the ElTo theme tokens, read like the Welcome app and the shell (`themes/soft-paper/theme.json` plus the user overlay `~/.config/elto/theme.json` or `$ELTO_THEME`). The overlay file is watched, so switching the theme or world restyles an open Trail live.

Tokens used: roles `surface`, `surfaceAlt`, `text`, `textMuted`, `accent`, `selection`, `divider`, `disabled`; shape `radiusWindow` (window and sidebar), `radiusCard` (tiles, rows, cards, art corners), `radiusPill` (breadcrumb, buttons, bars); fonts `serif` and `sans`; option `motion`. The folder, drive and snail art is drawn in QML from these roles (`FolderArt.qml`, `DriveArt.qml`, `SnailArt.qml`). Mono icons (`icons/`, white SVG) are tinted with `LIcon.qml`, the same method as Welcome. The garden-tab style (Night Garden) draws its dark, teal-edged folder from the world colours and overlays a per-type glyph (`icons/glyph-*.svg`, original art by Mostafa Helal) on folders named Documents, Pictures, Music, Downloads, Garden or Projects; every other folder gets the plain garden-tab art, and other worlds are unaffected.

Limits: the schema has no spacing or icon-stroke tokens yet, so layout sizes and icon stroke width are fixed constants in the QML. Derived shades (hover, art shading, stripes) are computed from the roles with `Qt.alpha`, `Qt.darker`, `Qt.lighter`, `Qt.tint`.

### Structural tokens (optional, all in `shape`, so a world apply carries them)

| Token | Values | Default | Effect in Trail |
| --- | --- | --- | --- |
| `shape.bevel` | 0 to 3 (px) | 0 | Raised or inset 3D edge on the window, nav buttons, breadcrumb (inset), file tiles, drive cards, Eject (Bevel.qml) |
| `shape.glass` | true or false | false | Light sheen and edge highlight (translucent window; real blur is a KWin effect, not set by Trail) |
| `shape.surfaceAlpha` | 0.3 to 1 | 1 | Window, sidebar and card opacity |
| `shape.folderArt` | manila, flat, outline, glass, classic95, aero, luna, chrome, garden-tab | manila | Era style of folder and drive art |
| `shape.cardArt` | paper, w95, vapor, aero, pearl, chrome, term, plain | from folderArt | Drive card look on This computer |
| `shape.pageLayout` | cards, grid, rows, tiles, gauge, table, columns, windows | from cardArt | Arrangement of the This computer page |
| `shape.folderView` | icons, list, details, content, tiles, cards, ls, names | from cardArt | Arrangement of folder contents |
| `shape.iconArt` | line, thin, bold, gloss, pixel, ascii | line | Era style of sidebar and file icons |
| `colors.folder` | colour | accent | Folder body colour for era folders |
| `shape.snail` | solid, outline, pixel, glass | solid | Style of the snail only |

Fonts come from `fonts.serif` and `fonts.sans`. Worlds use free OFL fonts (VT323, Exo 2, Inter, IBM Plex Mono, Noto). A font that is not installed falls back through fontconfig to the default sans; install the font package in the image to get the real face. No font scale token exists, so pixel fonts such as VT323 look small.

## License

Trail (this directory) is licensed under the GNU General Public License v3.0 or later; see LICENSE. Files adapted from KDE Dolphin keep their GPL-2.0-or-later SPDX headers and copyright; the combination is distributed under GPL-3.0-or-later, as GPL-2.0-or-later permits. NOTICE lists what was adapted and from which upstream commit. The rest of the ElTo repository is not GPL; see the repository root LICENSE.
