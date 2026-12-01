# QP window decoration (Aurorae): spec + mock
Level: L0 design plus an L1 generator check (all SVG parse as XML, 18 decoration ids present, cells tile). The mock is Chrome rendering the SAME piece geometry the generator writes, with a stand-in font (Noto Sans, not Plex) and a sample client. It is NOT KWin. Nothing here is proven in KWin or at 125/150 percent in KWin (L2).
Files: gen_aurorae_qp.py (reads tokens.json, writes ElToQP and ElToQPDark: decoration.svg, minimize/maximize/restore/close.svg, <Name>rc, metadata.desktop), window-decoration-mock.png, scale-check.png. Everything is generated from tokens, none is hand-drawn. Install = copy a folder to ~/.local/share/aurorae/themes/, same as the old ElToClassic path. Aurorae has no auto light/dark: two themes, and the mode switch must also pick the theme.

## Spec (logical px; every size is a multiple of 4, or the 1px hairline)
| Item | Value |
|---|---|
| Title bar height | 32, bottom divider 1px `border` |
| Title bar fill | focused `surface` (#FFFFFF / #202623); unfocused `background` (#F3F4F2 / #171B19) |
| Title | left aligned, vertically centred, 13 px (token `ui`), weight 500, IBM Plex Sans (set in the Window Title font setting, 10 pt; Aurorae takes the font from KDE settings, not the SVG). Text left inset 12. Focused `textPrimary` (15.6:1 light, 13.1 dark); unfocused `textSecondary` (4.57 light, 7.77 dark) |
| Buttons | order left to right: minimize, maximize/restore, close (RightButtons=IAX), nothing on the left. 28 x 24 hit area, gap 4, 8 from the right edge, top margin 4, radius 6 on hover/pressed |
| Glyphs | Lucide (ISC): minus, square, copy (restore), x. 14 px, stroke 1.75, round caps. Rest `textSecondary` (5.04 light, 6.88 dark); hover `textPrimary` on `surfaceHover` (12.3 / 9.6); pressed `textPrimary` on `border`. Close hover and pressed: fill `danger` (#B74747 / #D98080) with glyph #FFFFFF (5.24:1) / #171B19 (6.09:1), pressed at 85% opacity. Unfocused: same glyph colour, no fill (the difference is carried by the bar) |
| Focus difference | three cues, not colour alone: bar fill (surface vs background), title colour, and outline colour (`borderStrong` vs `border`) |
| Window outline | 1px. Focused `borderStrong` (#8E968E / #6E7E75), unfocused `border` (#D9DEDA / #39443D). This differs from the page-border rule (cards use `border`): the window outline is what separates a window from the desktop, so it takes the strong token when focused |
| Corner radius | top corners 10 (radiusWindow). Bottom corners square, 0. Reason: Aurorae corner cells are only as wide as the frame border (1px here) and the client area is a rectangle KWin does not clip, so a rounded bottom would leave client corners sticking out. Top works because the top cells are wider (TitleBorderLeft/Right 12). Consequence: an ElTo QML app that draws its own 10px window rectangle must drop that radius when server-side decorated, or its bottom corners show a mismatch |
| Frame | left/right/bottom border 1px (the outline itself, no inner frame), top border 0 |
| Resize | 8px transparent padding on all four sides (PaddingLeft/Right/Top/Bottom=8) as the resize zone, plus the corners. Not visible. KWin treats padding as resize-only area (my reading of Aurorae, unverified) |
| Maximized | no outline, no radius, no padding; title bar keeps height 32 and divider (TitleEdge*Maximized set; padding is dropped by KWin when maximized, unverified) |
| Shadow | see below |

## Shadow: decision needed (Option A recommended)
Cards: no shadow, as the page-border spec says. For windows the rule is a question, and the mock shows both on one sheet.
- Option A, no shadow anywhere (recommended, keeps the zero-shadow rule with no exception): the focused window is separated from the desktop by the `borderStrong` outline (2.76:1 against `background` light, 4.06 dark, computed) and the surface/background step. In the mock the focused window overlapping an unfocused one reads clearly. Cost: two windows of the same colour touching are separated only by a hairline; on a busy dark wallpaper the outline carries it.
- Option B, window-only exception: a soft shadow on windows only (mock: focused 0 6px 20px at 18% of #202522, unfocused 0 2px 8px at 10%), never on cards, popups or the lock/greeter. Better depth, but it is a visual change from the rest of QP. Aurorae builds a shadow from its padding cells (drawn in the SVG as gradients), so B needs padding of at least 20 instead of 8 and extra gradient art in each cell; a second generator pass, not free. KWin also has its own shadow setting for decorations; I did not verify which wins for Aurorae.
My pick: A. If windows blur into the desktop in the VM at the unfocused state, take B for the focused window only.

## 125% and 150% (scale-check.png: Chrome device pixels, 6x zoom, light and dark at 100/125/150)
- Whole-pixel sizes: 32, 28, 24, 12, 8, 4 all land on whole device pixels at 125% (40, 35, 30, 15, 10, 5) and 150% (48, 42, 36, 18, 12, 6). The old template's 10px border and 20px button height had fractional results at 125% (12.5), which is one likely reason the current bar looks wrong. Not confirmed.
- Hairline: the 1px line becomes 1.25 or 1.5 device px. In the Chrome check it renders as a slightly soft line at 125% and a slightly heavier soft line at 150%, still clean, no double line or gap, glyphs stay centred. KWin's own Aurorae renderer may differ. If it looks soft in the VM, the fallback is to draw the outline at the exact device width through a KWin per-scale theme variant; do not widen the stroke.
- The title font is point-sized from KDE settings, so it scales with the screen; check it is the same 13 px optical size in the VM.
- Honest limit: I cannot check KWin's rendering here. The implementer VM run should screenshot the focused and unfocused window at 100/125/150 in light and dark, plus close hover, and a maximize and restore.

## Unproven / risks
1. KWin renders these cells, padding and TitleBorder values as I read them (corner cells wider than the side border). If Aurorae derives margins from the corner SVG sizes, the frame thickens (same risk the old follow-radius README notes).
2. Button glyph states use ids active/hover/pressed/inactive as the old template did; a `deactivated` state for disabled buttons is not drawn.
3. RTL (Arabic): KWin mirrors the button order; I did not render a mirrored mock; Plex Sans Arabic title not rendered.
4. Theme switch: two themes, light/dark, must be switched with the colour scheme (kwinrc [org.kde.kdecoration2] library=org.kde.kwin.aurorae, theme=__aurorae__svg__ElToQP / ElToQPDark: key names from my memory of KWin, verify in the VM).
5. The three-state button hit area (28x24) is below 44; common for title bars and keyboard operable; flag if he wants larger.
