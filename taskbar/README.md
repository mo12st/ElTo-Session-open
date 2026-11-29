# Taskbar backend (Waybar default, ElTo dock taskbar as an option)

Status: built per spec a5990471 (path 1). Verified in a VM only (L2, see the PR); nothing here is hardware-tested.

- `elto-taskbar-backend waybar|elto|status|reload`: starts or stops Waybar and the bridge. Idempotent. If Waybar is
  missing or exits within 5 s it falls back to the ElTo taskbar and exits 1. `elto-session` calls it once at start.
- `waybar_gen.py`: writes `~/.config/elto/waybar/config.jsonc` and `style.css` from the active theme tokens
  (surface, surfaceAlt, text, accent, divider, radiusCard, sans font). Warning and critical battery use `colors.warn` and
  `colors.danger` when the theme has them, otherwise fixed amber and red.
- `bridge.py`: window buttons for Waybar (KWin has no foreign-toplevel). Text only, no icons, no reorder. At most 12
  buttons plus a "+N" button, config rewrites debounced to 300 ms, clicks go through a FIFO to the one helper process,
  titles are XML-escaped, the Welcome tour window is skipped. It also hides Waybar while any window is fullscreen
  (SIGUSR1 toggles, so the bridge tracks the state).
- Runtime state: `$XDG_RUNTIME_DIR/elto-waybar/` (mode 0700). `active` holds `waybar` or `elto`; `Dock.qml` hides the dock
  only while it says `waybar`, so a missing file shows the dock.

Options read from `theme.json` (`options`): `taskbarBackend` waybar|elto (unknown or missing = waybar),
`waybarPosition` top|bottom|left|right (default bottom while the notch is shown, otherwise top),
`waybarHideOnFullscreen` (default true), `waybarWindowButtons` (default true). The top margin that clears the notch
(`notch.idleHeight` + 6) applies only for `top` with the notch shown. Left and right bars shorten button titles to 3
characters. The option keys are not yet in the theme contract (elto-worlds/HANDOFF.md) or the store page.
Waybar is a distro package (`waybar` in lists/10-session.packages, MIT), not bundled.
