# Quiet Precision page/container border: one spec for every QP surface
Status: L0 spec from tokens.json v0.9 and theme.json (PR #155 branch). Applies to: lock screen cards, greeter card, settings page container and cards, popups. I did not see what he called out on the settings screens, so this is the token-exact rule, not a reaction to his comment.

| Property | Value | Source |
|---|---|---|
| Width | 1 px, solid, inside the item (QML `border.width: 1`; Rectangle borders are drawn inside the bounds in Qt Quick) | tokens "1px borders" |
| Color, light | `border` #D9DEDA | tokens.light.border |
| Color, dark | `border` #39443D | tokens.dark.border |
| Fill | `surface` (light #FFFFFF, dark #202623) on a `background` page (#F3F4F2 / #171B19) | tokens |
| Corner radius | 8 px for cards and containers (radii r8); inner controls (fields, buttons) 8; small chips and icon wells 4 to 6; top-level window 10 (theme.json shape.radiusWindow) | tokens.radii, theme.json shape |
| Shadow | None. Not permitted on page containers, cards, popups or the lock/greeter cards. theme.json already sets shadowAlpha 0, shadowBlur 0, shadowOffsetY 0. Separation comes from the 1 px border and the surface/background step only. | theme.json |
| Hover / selected | Fill moves to `surfaceHover` (#E1E6E2 / #333D36); the border stays `border`. Selected row: accent text/indicator, not a thicker border. | tokens |
| Strong border | `borderStrong` (#8E968E / #6E7E75) only for controls that must be found at rest (text inputs, checkboxes), never on page containers | tokens |
| Focus | 2 px ring in `focus` (#397EA8 light, #83B7D3 dark), replaces the 1 px border on the focused control (same outer size) | LockScreen.qml |
| Nesting | A container inside a container uses `surfaceSecondary` fill and keeps the 1 px `border`; never a second shadow or a double border | rule |
| Screen frame (new, only in the lock/greeter variant mocks) | Optional 1 px `border` hairline, inset 24 px from the screen edge, radius 10. It frames the screen, it is not a card. Only if he picks variants A or B. | mock |

Matches what I built in LockScreen.qml and the elto-qp greeter: yes for cards (media card, greeter card: 1 px border token, radius 8, no shadow) and focus (2 px focus color). Differences to watch:
1. In LockScreen.qml the password field rests on 1 px `border`, not `borderStrong`. Contrast of `border` vs its surface (computed) is 1.36:1 (light) and 1.52:1 (dark). WCAG 1.4.11 asks for 3:1 on the boundary of an input. `borderStrong` gives 3.04:1 (light) and 3.60:1 (dark), which meets it. Proposal for the field at rest: `borderStrong`; for the settings app inputs the same. This changes LockScreen.qml and the greeter (not changed yet, mock-first). Containers and cards stay on `border`.
2. The focus ring (computed): #397EA8 vs #F3F4F2 is 4.03:1 and vs #FFFFFF 4.45:1 (light), #83B7D3 vs #171B19 is 8.02:1 (dark). Above 3:1, fine.
3. The settings app (elto-control) today draws Soft paper borders from its own old theme, not these tokens; it needs the same border/radius tokens read from Theme.qp, not hard-coded numbers.
4. Qt Quick draws a 1 px border at fractional scale as a blurry line. For 125 and 150 percent scaling, the implementer should check the border looks crisp in the VM; this is unverified.
Decision for him: confirm "no shadow anywhere, border only", and say whether the page container in the settings app should show the border at all on the `background` page (my reading: yes, 1 px `border`, because there is no shadow to separate it).
