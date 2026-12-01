# Performance audit: polling ban (L0, static read of main a78418c, nothing measured or run)

| Where | Timer | Verdict |
| --- | --- | --- |
| panel-widgets/Notch.qml playerctl | 2 s repeat, spawns a process | PATCHED: `playerctl --follow` (MPRIS D-Bus signals), restart 5 s after exit |
| lock/LockScreen.qml clock | 1 s repeat | PATCHED: one wake per minute aligned to the minute |
| lock/LockScreen.qml playerctl | 2 s repeat, spawns `sh` each time | TODO: same `--follow` pattern through Exec.qml (needs a streaming runner) |
| lock/LockScreen.qml authenticator retry | 1 s while locked | Keep: it is a retry of PAM start, not state polling. Could use onFailed only; behavior risk, VM needed |
| panel-widgets/Dock.qml backend file | 2 s reload | TODO: the watch fails only when the file is missing. Fix: the session or elto-taskbar-backend creates `$XDG_RUNTIME_DIR/elto-waybar/active` (empty) at start, then drop the timer |
| panel-widgets/DockSpaces.qml | python3 helper every 2 s (pollMs) | TODO: biggest cost (a python3 spawn per tick). Replace with KWin D-Bus `org.kde.KWin.VirtualDesktopManager` signals (`currentChanged`, `countChanged`) via a long-lived `dbus-monitor` or `gdbus monitor`; or Quickshell has no VD API |
| elto-control NetworkPage | rescan 1.2 s one-shot after a scan | OK (one-shot) |
| BluetoothPage 10 s, PowerPage 4 s, Notch closer/kb/hide, Notification expire, Welcome 1.5 s | one-shots, or only while installing | OK |
| QuickDrawer nmcli radio | check on open only | OK, not a timer |
| SystemClock in Notch/TopBar/Clock | minute precision | OK |

## quickshell RSS (573 MB finding): hypotheses, nothing measured
1. Several `elto-windowlist` helper instances: `WindowList {}` is created in Dock.qml, TaskbarPills.qml, Wallpaper.qml (inside the per-screen window, so once per screen) and Notch.qml. Each is a Process with its own Wayland connection and a growing ListModel. Fix: one shared WindowList singleton (the "shared window-tracking layer" the review advice asked for).
2. Per-screen duplication: Wallpaper, Notch and docks are in `Variants` over screens, each with its own images and shadow Repeaters (5 translucent shapes per notch).
3. Wallpaper decode: 1920x1200 sourceSize is fixed per screen; a 4K screen still decodes 2 Image items (one fallback, one user file) at once. Make the second Image load only when the first has failed, and size by screen.width.
4. Video/engine wallpapers (QtMultimedia, wallpaper engine process) are separate processes and also count against the session.
5. Arch glibc arenas: `MALLOC_ARENA_MAX=2` in session/elto-session is a cheap, common RSS cut for Qt apps. `QSG_RENDER_LOOP=basic` and software rendering in the VM inflate RSS versus hardware, so the 573 MB figure from the VM is not a hardware number.
Measure first (VM): `ps -o rss,cmd -C quickshell,elto-windowlist,python3`, `grep -c windowlist` processes, then `quickshell` RSS after removing each item one at a time. Without that, none of these is proven.
