Proposed edit to session/elto-session (shell track file, for the implementer). Keep the current direct launch as fallback.

Replace `quickshell -p "$ROOT/panel-widgets/elto-shell.qml" &` and the welcome line with:

    if systemctl --user show-environment >/dev/null 2>&1; then
      systemctl --user import-environment WAYLAND_DISPLAY XDG_SESSION_TYPE XDG_CURRENT_DESKTOP QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME DBUS_SESSION_BUS_ADDRESS LIBGL_ALWAYS_SOFTWARE ELTO_ROOT ELTO_WINDOWLIST
      systemctl --user start elto-shell.service elto-delayed.timer
    else
      quickshell -p "$ROOT/panel-widgets/elto-shell.qml" &
      [ -x "$ROOT/welcome/elto-welcome-autostart.sh" ] && "$ROOT/welcome/elto-welcome-autostart.sh" &
    fi
