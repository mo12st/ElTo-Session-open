# elto-services

Shell supervision with systemd user units. No new daemon: systemd restarts the existing Quickshell shell.

- `units/elto-shell.service`: Quickshell shell, Restart=on-failure, 1 s delay. After 5 crashes in 60 s it stops and OnFailure starts the fallback panel.
- `units/elto-fallback-panel.service` + `fallback-panel/`: minimal Waybar (window list, clock, "Restart shell", "Reset ElTo config"). Waybar is already an ElTo dependency.
- `elto-reset-config`: safe mode. Moves ~/.config/elto to ~/.config/elto.bak-<time> (never deletes), then restarts the shell.
- `units/elto-delayed.timer` + `elto-welcome.service`: starts Welcome 20 s after login instead of during it. Other non-urgent items can be added to the same timer when they exist.
- `elto-session.patch.md`: the edit for session/elto-session (shell track file, not changed here). Falls back to today's direct launch when no user systemd is available.

Settings (elto-control, customize) are launched on demand, not long-running, so they get no unit.

Install paths (install.sh change for the implementer): units to /usr/lib/systemd/user/, the rest to /opt/elto-session/services/.

## Verification
Implemented. Static: sh -n, JSON parse. `systemd-analyze verify` could not run in my sandbox (no systemd). Not VM-tested, not hardware-tested. Needs VM checks: kill -9 quickshell restarts it; 5 kills show the fallback panel; Reset button backs up and restarts; Welcome appears about 20 s after login; user systemd exists in the SDDM session.
