# Dock variants (shell side)

Status: **CONCEPT.** L1 only: the QML passes `qmllint` and both variants plus the fallback case load in
Quickshell under a nested KWin in a container. Nothing has run on a real screen, so appearance and
behaviour are unproven until the implementer runs the VM plan at the bottom.

Contract: `elto-worlds/HANDOFF.md` section 2 (worlds foundation, PR #36). The overlay key is
`options.dock`, the only real values are `island` and `bar`, and any other value falls back to
`island`. The shell side below implements exactly that.

## What exists

| id | file | what it is |
| --- | --- | --- |
| `island` | `DockWindow.qml` (+ `DockWindowBlur.qml`) | unchanged floating island: rounded, centred, floating margin above the screen edge |
| `bar` | `DockBar.qml` (+ `DockBarBlur.qml`) | full-width strip pinned to the bottom edge: no floating margin, no island rounding, same contents and behavior otherwise |
| `segments` | `DockSegments.qml` | the approved n1 concept: three floating pills on the bottom edge - launcher + Settings left, pinned apps and running-window tasks in the centre island, the clock right. Same contents, tokens and behaviour as the island; bottom edge only |

Both variants read the same `dock` section of the theme, so a world needs no second dock block and
`themes/soft-paper/theme.json` is untouched. Only these keys are used: `height`, `radius` (island
only), `bottomMargin` (island only), `tile`, `icon`, `gap`, `pad`, `pillWidth`, `pillHeight`,
`color`, `glass`, `opacity`, `blur`, `pinned`, `glyphs`.

`bar` specifics:

- The strip is exactly `dock.height` tall and the window is `dock.height + 44` tall; the extra 44 px
  is transparent room for the right-click Pin/Unpin menu, and the window mask keeps clicks there
  falling through.
- A 1 px hairline (`Theme.divider`, or white at 50 % in glass mode) plus a 10 px inner shade replace
  the island's stacked outer drop shadow, because a flush strip has nowhere to cast one.
- Window pills sit in a clipped area between the pinned cluster and the right padding, so a long
  window list never spills past the screen edge.
- No snail mark: HANDOFF.md says the bar keeps the same contents as the island, so nothing was added
  to it. If the user wants the snail at the end of the bar that is an artistic addition and needs his
  approval first.

## Task styles and pinned behaviour (island and bar)

`dock.taskStyle` (optional, default `pill`) picks how open windows are drawn. `pill`, `button` and
`label` are the text tasks above. `icon` is the Windows/macOS pattern (CONCEPT, L1 only until the
implementer's VM run): one icon tile per running app (`DockTaskIcon.qml`), windows of one app grouped
into a single tile with a small count, no text; the app icon comes from the icon theme, the generic
window glyph only when nothing resolves. Apps that are pinned never get a task tile: their running
state rides on the pinned slot, and a left click there focuses the window instead of launching a
second instance (right click still opens Pin/Unpin). The tile holding the active window keeps the
hover halo and a wider indicator bar. Hovering any pinned slot or task icon shows a small title
tooltip above the dock; thumbnail previews are not possible in this shell (KWin has no
foreign-toplevel and the window list is the elto-windowlist helper), so the tooltip is the stand-in.
Focus-or-launch, the active halo and the tooltips apply in every task style, not only `icon`.
The grouping and matching logic lives in Dock.qml (`windowGroups`, `windowsForPinned`,
`activateOrLaunch`); the variant files only draw it.

## Shared layer, one view per variant

`Dock.qml` is the model and the only place with behaviour: the pinned list from the theme overlay, the
window list, `openApps`/`activeApp`, `pin`/`unpin`/`entryFor`, and the resolved `style`. Each variant
file is a `PanelWindow` that draws that model and nothing else: it takes `required property var dock`,
declares its own `style`, and refuses to show unless `dock.style` matches. Adding a variant never
touches the model, the window tracking or the theme schema, and both variants share one `dock` theme
section instead of forking it.

## How a variant is chosen

```
overlay ~/.config/elto/theme.json   options.dock
        -> Theme.qml                Theme.dockStyle  (optionsT.dock, already live-watched)
        -> DockStyle.qml            DockStyle.resolve(id)
        -> Dock.qml                 picks the window file and loads it once per screen
```

`DockStyle.resolve()` is the fallback rule from the contract in one place: absent, empty, unknown or
reserved ids all return `island`, so a world or a hand-edited overlay can never leave the session
without a dock. A value that is present but unknown or not implemented warns once in the shell log
(`ELTODOCK unknown or unsupported dock style '<id>', falling back to island`) and then behaves as
island. A user-facing warning belongs in the Theme or Control page that owns the picker, not here.
Each variant window also refuses to show itself unless `dock.style` matches its own id, which is a
second lock against a stale instance.

Switching is live: the overlay is watched by `Theme.qml`, `Dock.qml` reloads the window on
`style` change, and a variant swap costs one Loader reload, not a shell restart.

## Registry (`panel-widgets/DockStyle.qml`)

| id | label | real | notes |
| --- | --- | --- | --- |
| `island` | Island | yes | current default and fallback |
| `bar` | Bar | yes | new in this PR |
| `segments` | Segmented Islands | yes | the Classic world's dock (n1 concept, approved) |
| `rail-dock` | Rail dock | no | reserved id, concept only, resolves to island |
| `console` | Console | no | reserved id, concept only, resolves to island |
| `hidden-thread` | Hidden thread | no | concept chip already shown in Customize, resolves to island |
| `ridge-shelf` | Ridge shelf | no | concept chip already shown in Customize, resolves to island |

The concept rows exist so the registry is the one list a picker can read (`DockStyle.labels()`
returns `[{ id, label, real }]`). They draw nothing: a concept id resolves to `island` until a
window file is added and its row is flipped to `real: true`. `rail-dock` and `ridge-shelf` may be the
same idea under two names from the concept art; that naming call belongs to the user, not here.

## Adding the next variant

1. Add `panel-widgets/Dock<Name>.qml`: a `PanelWindow` with `required property var dock`, a
   `readonly property string style: "<id>"`, `visible: dock.style === style`, and the same
   `mask`/menu pattern as the other two. Draw only; all logic stays in `Dock.qml`.
2. Optional `Dock<Name>Blur.qml` that inherits it and adds `BackgroundEffect.blurRegion`.
3. Flip the registry row to `real: true` and fill `window`/`blur`.
4. Read look values from the `dock` theme section; only add a new theme key when no existing key can
   carry the meaning, and then it is a `world.schema.json` change owned by the worlds track.
5. Add the id to the VM plan below.

## Right-click menu (`DockMenu.qml`)

One shared menu component used by every variant: `Open <App>` (launches the desktop entry), the
entry's own desktop actions (`New Window` and friends, at most three) when it declares any, a
hairline separator, then `Pin to taskbar` / `Unpin from taskbar`. The item list is built in
`Dock.qml` (`menuItems`), the variants only position the menu above their bar or pill and keep it
in the input mask. The island, bar and segments windows grew transparent headroom above the dock
so the taller menu has room to open; the mask still limits input to the dock and the menu, so
clicks elsewhere fall through. Pin/Unpin reads the live pin state, not the state at menu open.

## Click to focus / minimize

Clicking a running window's task button focuses it; clicking the button of the window that already
has focus minimizes it (`focusOrMinimize` in `Dock.qml`, used by the pinned slots, the text pills
and the icon tiles in every variant). Minimize needs the windowlist helper's `minimize <uuid>`
command (this PR adds it to `plugin/windowlist/elto-windowlist.c`: it sets `MINIMIZED`; `activate`
now also clears `MINIMIZED` so clicking a minimized window's button restores it). On an older
helper binary the minimize line is ignored and the click is a harmless no-op. `WindowList.qml`
also tracks the `isMinimized` role (state bit 2).

## `trayStyle: "quiet"`

`DockSystemArea.qml` accepts a new `trayStyle` value `quiet`: the Settings entry and the clock
stay, the volume/network/battery readouts are hidden. The Classic world uses it. Unknown values
still fall back to `text`.

## Not changed here (open decisions)

- **Screen space.** Both variants use `exclusionMode: ExclusionMode.Ignore`, like the island today, so
  maximized windows draw under the bar. Reserving the strip needs the menu in its own window (or a
  bigger exclusion zone than the strip), which changes window layout for the whole session, so it
  waits for the user's and the implementer's call.
- **Pickers.** `panel-widgets/customize.qml` and `elto-control/AppearancePage.qml` still list
  `island` / `ridge-shelf` / `hidden-thread` as literal arrays and belong to the Theme and Control
  tracks. Until one of them reads `DockStyle.labels()`, the bar is chosen by the world
  (`options.dock: "bar"`) or by editing the overlay, not by a chip in the UI.
- **Worlds.** All nine worlds in `elto-worlds/worlds/` currently declare `options.dock: "island"`;
  their concept-art bar arrangement lives in `layout.bar`. Flipping one world to `"bar"` is a
  one-word change in that world's `world.json` and belongs to the worlds track.

## The four taskbar styles (the user asked for them on Nov 29)

In his own words on 29 Nov, 3:23 AM: "يب ضيف الاشكال دي وافتكر حط لوجو ايلتو الاصلي" (yes, add these
shapes, and remember to put the original ElTo logo). So: all four styles from his concept sheet, each as
its concept draws it, with his logo as the launcher mark. They are new rows in the registry, so a world or the overlay picks one with
`options.dock`:

| id | label | file | what it is |
| --- | --- | --- | --- |
| `paper-ribbon` | Paper Ribbon | `DockRibbon.qml` | thin full-width strip on the top edge: snail, one button per open window, workspace dots, then the readouts and clock at the right |
| `floating-islands` | Floating Islands | `DockIslands.qml` | the same contents in three rounded panels floating along the top edge: snail and dots, windows and clock, readouts |
| `bottom-dock` | Bottom Dock-Bar | `DockBottomBar.qml` | one floating rounded bar centred on the bottom edge: snail tile, one icon tile per pinned app and per open window, divider, clock and readouts |
| `side-rail` | Side Rail | `DockSideRail.qml` | narrow vertical rail on the left edge: snail tile, icon tiles, workspace dots, clock and battery at the bottom |

Shared pieces, so the four styles stay one implementation:

- `DockLogo.qml` draws the launcher mark: the user's own snail, `panel-widgets/assets/elto-logo-mint.png`
  (the transparent PNG he sent, cropped to the shape). Only the shape is used. `MultiEffect` colorizes it
  with `Theme.text`, the same token every other icon in the shell is tinted with, so the mark takes the
  theme's colour and has no colour and no tile of its own: on the soft-paper bar that is `#283a32` on
  `#f6f1e4`, 10.69:1. The file sits inside `panel-widgets` on purpose, because `session/install.sh` copies
  that whole directory to `/opt/elto-session` and a path outside it (`../elto-core/...`) resolves in the
  repo and leaves a blank mark in the installed session, which is what the first VM run showed.
- `DockSpaces.qml` + `dock-desktops.py` read KWin's virtual desktops over D-Bus
  (`org.kde.KWin /VirtualDesktopManager`), and `DockDots.qml` draws one dot per desktop with the
  current one filled; a click switches desktop.
- `DockSystemArea.qml` supplies the readouts and the clock in every style.

**Living with the Notch.** `paper-ribbon` is a full-width 30px strip on the top edge and the notch is a
top-centre island, so the two overlap in the middle; on the VM the ribbon covers most of the notch. The
notch is not touched here, because whether the notch keeps the top edge is the user's open decision
(#72). The three ways it can go, for him to pick from: (a) the notch sits above the ribbon and the
ribbon's middle keeps clear of the notch width, so the two share the edge; (b) in ribbon mode the notch
collapses into the ribbon and the clock and quick settings move into it; (c) ribbon mode keeps the edge
and the notch moves to the opposite edge or is turned off for that world. All three are layout work in
the notch/ribbon pair, not in the dock model.

**Living with the Notch.** `paper-ribbon` is a full-width 30px strip on the top edge and the notch is a
top-centre island, so the two overlap in the middle: on the VM the ribbon covers most of the notch. The
notch is not touched here, because whether it keeps the top edge is the user's open decision (#72). The
three ways it can go, for him to pick from: (a) the notch sits above the ribbon and the ribbon's middle
keeps clear of the notch width, so the two share the edge; (b) in ribbon mode the notch collapses into
the ribbon and the clock and quick settings move into it; (c) ribbon mode keeps the edge and the notch
moves to another edge or is off for that world. All three are layout work in the notch/ribbon pair, not
in the dock model.

Nothing here changes window tracking, pinning, launching or the two existing variants. The styles are
selected by id, and the Customize and Control pickers still list their own hardcoded arrays: they are
the Theme/Control tracks and read `DockStyle.labels()` when they get to it.

## Task button icons

A window button draws the app's own icon, and the generic window glyph only when nothing resolves.
`AppIcons.qml` is the one place that decides:

1. the desktop entry behind the window's app id: exact id, id + `.desktop`, the last id segment, then a
   scan of every entry by id, `StartupWMClass` and display name;
2. that entry's `Icon=`, then the app id itself, then the entry id as icon names;
3. the first name the icon theme can resolve (`Quickshell.iconPath(name, true)`, which returns `""` for a
   missing icon instead of a missing-texture square).

Two things this works around, both worth fixing upstream when their lanes get to it:

- **Our own apps used to report the same app id.** Every ElTo app is a Quickshell config, and Quickshell
  reports `org.quickshell` for all of them unless the config sets `//@ pragma AppId <id>` (or
  `QS_APP_ID`). Each app's root QML now sets one, matching its desktop file name: `trail`,
  `elto-welcome`, `elto-control`, `elto-customize`, `elto-worlds`. Until a window from one of those
  configs has been seen on a real session, a window that still reports a default id (or none) is matched
  by its title against the desktop entry names instead: exact, or the title starting with the name and
  then a separator, longest name wins. That covers Trail, "This computer" (title "Trail"), Welcome,
  ElTo Control and Customize.
- **Icon names arrive with PR #105.** Until it lands, the desktop files point `Icon=` at absolute paths
  (`/opt/elto-session/icons/lucide/folder.svg`), which `iconPath` resolves like any other path; after it,
  they name hicolor icons (`trail`, `elto-control`, ...). The resolver handles both because it only ever
  asks the icon theme for a name and takes what comes back.

## Checked in CI (a container, not the VM)

`.github/workflows/panel-smoke.yml` runs `panel-widgets/dock-smoke.sh` in the same disposable Arch
container as the panel smoke. It starts one nested KWin, then loads `dock-smoke.qml` (the dock and
nothing else) seven times with a different overlay:

| case | overlay `options.dock` | expected `ELTODOCK variant` log |
| --- | --- | --- |
| absent key | key not set | `island` |
| bar | `"bar"` | `bar` |
| fallback | `"nonsense"` | `island` |
| Paper Ribbon | `"paper-ribbon"` | `paper-ribbon` |
| Floating Islands | `"floating-islands"` | `floating-islands` |
| Bottom Dock-Bar | `"bottom-dock"` | `bottom-dock` |
| Side Rail | `"side-rail"` | `side-rail` |

The workspace dots are covered by the same run: the log carries `ELTODOCKSPACE <n> desktops, at <i>`
from the desktop reader against the nested KWin.

It also fails on a real QML load failure (`is not a type`, `Cannot load`, `module ... not found`,
`ReferenceError`, `Cannot read property`) or if Quickshell dies. The real window-list helper is a C
binary that is not in the container, so the script points `ELTO_WINDOWLIST` at a silent stand-in.

What that does **not** prove: how either dock looks, that the bar's geometry and clipping are right on
a real screen, window interactions, glass/blur, or anything about the live session. That is the VM plan
below.

## VM test plan (for the implementer)

Environment: the usual ElTo VM with the session running. The bar needs a real window list, so
`/tmp/elto-windowlist` (or `ELTO_WINDOWLIST`) must be running as usual.

1. **Island unchanged (regression).** Overlay without `options.dock`, or `"island"`. Expect exactly
   today's floating island: rounded, centred, margin under it, pins, pills, Pin/Unpin menu.
   Screenshot `dock-island.png`.
2. **Bar.** Set `"options": {"dock": "bar"}` in `~/.config/elto/theme.json` (or apply a world whose
   `options.dock` is `bar`). Expect, without restarting the shell: the island disappears, a
   full-width strip appears flush on the bottom edge with square corners, one hairline on top, the
   same pinned icons at the left, the divider, and one pill per open window. Screenshot
   `dock-bar.png` at 1280x720 and at the VM's widest mode.
3. **Live switch back.** Set `"island"` again. Expect the bar to disappear and the island to come
   back in the same session. Screenshot `dock-back-island.png`.
4. **Fallback.** Set `"ridge-shelf"` (or `"nonsense"`). Expect island, one warning line
   `ELTODOCK unknown or unsupported dock style ...` in the shell log, and no load error. This is the
   contract's fallback rule.
5. **Bar contents, multiple windows.** Launch two apps (e.g. Kate, Dolphin): pills appear for both,
   clicking a pill raises that window, right-clicking a pill opens Pin/Unpin above the strip and the
   menu is not clipped by the screen edge, left-clicking a pinned icon launches it. Close one: its
   pill goes away and the divider disappears with the last pill.
6. **Overflow.** Open enough windows to pass the screen width. Expect pills to be clipped at the
   right padding, nothing drawn past the strip, no shell error.
7. **Glass.** Toggle `dock.glass` true in the bar: hairline becomes white, the 1 px border appears,
   text stays readable. Screenshot `dock-bar-glass.png`.
8. **Blur.** Set `dock.blur: true` in the bar. If `BackgroundEffect` is unavailable, the log shows
   `ELTODOCKBLUR unsupported, plain dock` and the plain bar still appears (this also fixes the old
   island behaviour, which stayed blank after a blur failure).
9. **Second monitor.** With two outputs attached, expect one bar on each screen, both flush to that
   screen's bottom edge, both tracking the same window list, and the Pin/Unpin menu opening on the
   screen where the click happened. Screenshot `dock-bar-dual.png`.
10. **Fullscreen.** Play a fullscreen window (video or a game window) in both variants. Expect the
    dock to keep its layer and not steal focus or input outside its own mask; the bar may sit over the
    fullscreen surface, which is the known `ExclusionMode.Ignore` consequence recorded above. Report
    what actually happens rather than what looks nicer.
11. **Restart.** With `options.dock: "bar"`, restart the session shell. Expect the bar to come back as
    a bar on the first frame, with no island flash, and no load error in the log.

Proof is the screenshots plus a clean shell log. Anything not covered above stays unproven; do not
merge on the strength of qmllint alone.

## Verification level (L0 design / L1 sandbox / L2 VM / L3 hardware)

- **L0 design:** this document, written against PR #36's contract (`elto-worlds/HANDOFF.md` 2).
- **L1 sandbox: reached.** `qmllint` passes on every QML file in the PR (`build, lint, secrets`), and
  the dock smoke loads both variants plus the fallback case in Quickshell 0.3.2 under nested KWin in
  the Arch container.
- **L2 VM: not reached.** Needs the plan above; that is the only place appearance, geometry, clicks,
  glass, blur, fullscreen and multi-monitor are decided.
- **L3 hardware: not reached.**
- No screenshots exist, because nothing here has ever been on a screen. Nothing was run on the machine
  where this was written either: no Qt or Quickshell was available there, so CI is the only place this
  code has executed.

## Per-world identity tokens (optional)

A world can give the dock its own identity through optional keys in the `dock` section of its theme
overlay. Every key is optional. Absent, mistyped or unknown values fall back to the default in the last
column, which is exactly what the dock drew before these keys existed, so a world that omits them is
unchanged and a typo can never produce a broken dock. `Dock.qml` resolves and validates them once
(`dock.look`); both variants only read the resolved values.

| key | values | what it changes | default |
| --- | --- | --- | --- |
| `dockMaterial` | `paper` `flat` `glass` `gloss` `bevel` | surface of the bar: flat fill, translucent glass with a light border, a gloss highlight band, or a two-tone bevel (light top and left, dark bottom and right, the 95 look) | `paper` |
| `dockRadius` | number | corner radius of the island (the bar variant is full width and has none) | `dock.radius` |
| `dockHeight` | number | bar height | `dock.height` |
| `dockButton` | `circle` `rounded` `square` | shape of the hover halo behind a pinned app | `circle` |
| `launcherMark` | `none` `dot` `label` `button` `logo` | leading mark before the pinned apps; `label` draws plain `launcherLabel`, `button` draws it as a clickable button with a caret that opens the app drawer, `logo` draws the world's own `launcherLogo` (plus `launcherLabel` when it is not empty) inside that button | `none` |
| `launcherLabel` | string | text for `launcherMark: "label"` or `"button"`; also drawn next to the logo when set | `Elto` |
| `launcherLogo` | string | path to the world's launcher art: absolute, or relative to the shell root (`icons/launcher/aero.svg`). Drawn untinted, never recoloured, and a missing file falls back to `launcherLabel` | empty |
| `launcherLogoSize` | number | height and width of that art in px, clamped to 10-40 | `22` |
| `clockStyle` | `text` `pill` `none` | clock in the system area: plain text, a pill, or none | `text` |
| `clockPosition` | `end` `start` | clock sits in the system area at the end, or at the leading edge | `end` |
| `trayStyle` | `text` `compact` `none` | status readouts: full with the Settings entry, smaller without it, or hidden | `text` |
| `activeIndicator` | `pill` `dot` `bar` `none` | how a running app is marked: filled halo, a dot under the tile, a short bar, or nothing | `pill` |
| `taskStyle` | `pill` `button` `label` | how an open window is drawn: the pill with a generic glyph, a flat button with the app's own icon, or the title alone | `pill` |
| `edge` | `bottom` `top` | which screen edge the dock sits on; the menu and the shadows follow | `bottom` |

Example, a world that wants a raised gloss bar at the top with a start label and dot markers:

```json
"dock": {
  "dockMaterial": "gloss",
  "dockButton": "rounded",
  "launcherMark": "label",
  "launcherLabel": "Start",
  "activeIndicator": "dot",
  "trayStyle": "compact",
  "edge": "top"
}
```

Proof level: the tokens are code-complete and the fallback path is the pre-existing rendering, but the
VM run is what proves it. Nothing here changes window tracking, pinning or launching.
