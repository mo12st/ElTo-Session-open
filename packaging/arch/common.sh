# Shared packaging logic for the ElTo pacman packages. SOURCED by PKGBUILD from the source tree
# being packaged ($srcdir/tree), so a stable tag always packages itself with its own file list.
# Truth for what the session installs is session/install.sh; packaging/scripts/drift-check.sh
# compares both on every CI run (differences are listed in packaging/arch/drift-allowlist.txt).
# Never writes outside the given package directory. No setuid, no systemctl, no edits of
# files owned by other packages.

# elto_list TREE LIST... : package names from elto-packages/lists/<LIST>.packages (comments stripped)
elto_list() {
  local R=$1 n; shift
  for n in "$@"; do sed 's/#.*$//' "$R/elto-packages/lists/$n.packages"; done | tr -s ' \t' '\n' | grep -v '^$' | sort -u
}

# elto_package_session TREE PKGDIR
elto_package_session() {
  local R=$1 P=$2 O=$2/opt/elto-session d from to ext
  install -d "$O" "$O/lock" "$O/session" "$O/welcome" "$O/i18n" "$O/elto-control" "$O/elto-files"
  cp -r "$R/panel-widgets" "$R/wallpaper" "$R/wallpapers" "$R/palette" "$R/themes" "$R/icons" "$R/textures" "$O/"
  cp -r "$R/lock/assets" "$O/lock/"
  # worlds manager, legacy hardware mode, taskbar backend
  cp -r "$R/elto-worlds" "$O/elto-worlds"; rm -rf "$O/elto-worlds/tests"
  chmod 755 "$O/elto-worlds/elto-wallpaper-engine" "$O/elto-worlds/elto-world"
  cp -r "$R/elto-legacy" "$O/elto-legacy"; rm -rf "$O/elto-legacy/tests"
  chmod 755 "$O/elto-legacy/elto-hwprobe" "$O/elto-legacy/elto-legacy-apply"
  cp -r "$R/taskbar" "$O/taskbar"; rm -f "$O/taskbar/test_waybar_gen.py"
  chmod 755 "$O/taskbar/elto-taskbar-backend" "$O/taskbar/bridge.py"
  cp -r "$R/elto-discovery" "$O/elto-discovery"; rm -rf "$O/elto-discovery/tests"
  install -m755 "$R/session/elto-splash" "$R/session/elto-supervise" "$O/session/"
  # welcome tour
  cp "$R/welcome/welcome.qml" "$R/welcome/LIcon.qml" "$R/welcome/apps.json" "$R/welcome/support.json" "$R/welcome/elto-welcome-autostart.sh" "$O/welcome/"
  cp -r "$R/welcome/app-icons" "$O/welcome/app-icons"; chmod 755 "$O/welcome/elto-welcome-autostart.sh"
  cp "$R"/i18n/*.json "$O/i18n/"
  # settings center (Control)
  cp -rL "$R"/elto-control/*.qml "$R/elto-control/theme-tool.py" "$R/elto-control/elto-update" "$R/elto-control/i18n.json" \
    "$R/elto-control/settings-map.json" "$R/elto-control/icons-manifest.json" "$R/elto-control/icons" "$O/elto-control/"
  chmod 755 "$O/elto-control/elto-update"
  cp -r "$R/elto-control/backup" "$O/elto-control/backup"; chmod 755 "$O/elto-control/backup/elto-backup"
  install -Dm644 "$R/elto-control/org.elto.Control.service" "$P/usr/share/dbus-1/services/org.elto.Control.service"
  install -d "$P/usr/share/kwin/scripts/elto-shortcuts"; cp -r "$R/elto-control/kwin-shortcuts/." "$P/usr/share/kwin/scripts/elto-shortcuts/"
  # Trail file browser
  cp -rL "$R"/elto-files/* "$O/elto-files/"
  # snapshots (files only: `elto-snapshots setup` is a user action, never run by the package)
  install -d "$O/elto-snapshots" "$P/usr/share/elto/snapshots"
  cp "$R"/elto-guardian/snapshots/gui/*.qml "$R/elto-guardian/snapshots/gui/i18n.json" "$O/elto-snapshots/"
  install -Dm755 "$R/elto-guardian/snapshots/elto-snapshots" "$P/usr/bin/elto-snapshots"
  install -Dm755 "$R/elto-guardian/snapshots/gui/elto-snapshots-gui" "$P/usr/bin/elto-snapshots-gui"
  install -Dm644 "$R/elto-guardian/snapshots/gui/elto-snapshots.desktop" "$P/usr/share/applications/elto-snapshots.desktop"
  install -Dm644 "$R/elto-guardian/snapshots/gui/elto-snapshots.svg" "$P/usr/share/icons/hicolor/scalable/apps/elto-snapshots.svg"
  install -Dm644 "$R/elto-guardian/snapshots/polkit/org.elto.snapshots.policy" "$P/usr/share/polkit-1/actions/org.elto.snapshots.policy"
  install -m644 "$R/elto-guardian/snapshots/config/snapper-root.conf" "$P/usr/share/elto/snapshots/snapper-root.conf"
  install -Dm755 "$R/elto-guardian/elto-doctor" "$P/usr/bin/elto-doctor"
  # executables, session entries
  install -Dm755 "$R/session/elto-session" "$P/usr/bin/elto-session"
  install -Dm755 "$R/session/elto-recovery" "$P/usr/bin/elto-recovery"
  install -Dm755 "$R/session/elto-deco-theme" "$P/usr/bin/elto-deco-theme"
  install -Dm755 "$R/session/check-no-plasmashell.sh" "$P/usr/bin/elto-check-no-plasmashell"
  install -Dm755 "$R/elto-control/elto-control" "$P/usr/bin/elto-control"
  install -Dm755 "$R/plugin/windowlist/elto-windowlist" "$P/usr/bin/elto-windowlist"
  printf '#!/bin/sh\nexec quickshell -p /opt/elto-session/elto-worlds/manager/ui/ManagerWindow.qml "$@"\n' > "$P/elto-worlds.tmp"
  install -Dm755 "$P/elto-worlds.tmp" "$P/usr/bin/elto-worlds"; rm -f "$P/elto-worlds.tmp"
  install -Dm644 "$R/session/elto.desktop" "$P/usr/share/wayland-sessions/elto.desktop"
  install -Dm644 "$R/session/recovery.desktop" "$P/usr/share/wayland-sessions/recovery.desktop"
  # polkit: the ElTo privileged helpers (each action is gated by org.elto.system.policy)
  install -d "$P/usr/lib/elto"; install -m755 "$R"/session/polkit/elto-priv-* "$P/usr/lib/elto/"
  install -Dm644 "$R/session/polkit/org.elto.system.policy" "$P/usr/share/polkit-1/actions/org.elto.system.policy"
  # desktop entries, icons
  install -Dm644 "$R/elto-worlds/elto-worlds.desktop" "$P/usr/share/applications/elto-worlds.desktop"
  install -Dm644 "$R/elto-control/elto-control.desktop" "$P/usr/share/applications/elto-control.desktop"
  install -Dm644 "$R/welcome/elto-welcome.desktop" "$P/usr/share/applications/elto-welcome.desktop"
  install -Dm644 "$R/elto-files/trail.desktop" "$P/usr/share/applications/trail.desktop"
  install -Dm644 "$R/elto-files/trail-computer.desktop" "$P/usr/share/applications/trail-computer.desktop"
  # Discovery launcher: hidden by TryExec while the optional `discover` package is absent
  sed '/^Exec=/a TryExec=plasma-discover' "$R/elto-discovery/store/elto-discovery.desktop" > "$P/elto-discovery.tmp"
  install -Dm644 "$P/elto-discovery.tmp" "$P/usr/share/applications/elto-discovery.desktop"; rm -f "$P/elto-discovery.tmp"
  install -Dm644 "$R/welcome/elto-welcome-autostart.desktop" "$P/etc/xdg/autostart/elto-welcome-autostart.desktop"
  for d in "$R"/icons/apps/*.svg; do
    install -Dm644 "$d" "$P/usr/share/icons/hicolor/scalable/apps/$(basename "$d")"
    install -Dm644 "$d" "$P/usr/share/pixmaps/$(basename "$d")"
  done
  install -d "$P/usr/share/icons/ElToApps"; cp -r "$R/icons/theme/ElToApps/." "$P/usr/share/icons/ElToApps/"
  while read -r from to; do
    case "$from" in ''|\#*) continue ;; esac
    for d in "$P"/usr/share/icons/ElToApps/*/apps; do
      ext=png; [ "${d#*/scalable/}" != "$d" ] && ext=svg
      [ -e "$d/$to.$ext" ] && ln -sf "$to.$ext" "$d/$from.$ext"
    done
  done < "$R/icons/theme/ElToApps/aliases.txt"
  # themes, lock screen, SDDM greeter
  install -Dm644 "$R/theme/qp-kde/ElToQP.colors" "$P/usr/share/color-schemes/ElToQP.colors"
  install -Dm644 "$R/theme/qp-kde/ElToQPDark.colors" "$P/usr/share/color-schemes/ElToQPDark.colors"
  install -d "$P/usr/share/aurorae/themes" "$P/usr/share/sddm/themes"
  cp -r "$R/aurorae/ElToClassic" "$R/aurorae/ElToQP" "$R/aurorae/ElToQPDark" "$P/usr/share/aurorae/themes/"
  cp -r "$R/spike/sddm/elto-classic" "$R/spike/sddm/elto-qp" "$P/usr/share/sddm/themes/"
  d="$P/usr/share/plasma/shells/org.elto.shell"; install -d "$d/contents/lockscreen"
  cp "$R/lock/metadata.json" "$d/"; cp -r "$R/lock/LockScreen.qml" "$R/lock/Exec.qml" "$R/lock/hijri.js" "$R/lock/assets" "$d/contents/lockscreen/"
  sh "$R/session/check-lock-files.sh" "$d/contents/lockscreen" || return 1
  # system defaults and behavior. NO identity files: /usr/lib/os-release, /etc/hostname, /etc/issue stay the host's.
  install -Dm644 "$R/elto-core/defaults/kdeglobals" "$P/etc/xdg/kdeglobals"
  install -Dm644 "$R/elto-core/defaults/kwinrc" "$P/etc/xdg/kwinrc"
  install -Dm644 "$R/elto-core/defaults/plasmashellrc" "$P/etc/xdg/plasmashellrc"
  install -Dm644 "$R/elto-core/defaults/mimeapps.list" "$P/etc/xdg/mimeapps.list"
  install -Dm644 "$R/elto-core/defaults/sddm.conf.d/elto.conf" "$P/etc/sddm.conf.d/elto.conf"
  install -Dm644 "$R/elto-core/behavior/00-elto.preset" "$P/usr/lib/systemd/system-preset/00-elto.preset"
  install -Dm644 "$R/elto-core/behavior/90-elto.conf" "$P/usr/lib/environment.d/90-elto.conf"
  # licenses
  d="$P/usr/share/licenses/elto-session"; install -d "$d/icons-source"
  for from in LICENSE NOTICE THIRD-PARTY-LICENSES.md CREDITS.md; do [ -f "$R/$from" ] && install -m644 "$R/$from" "$d/$from"; done
  cp "$R/icons/theme/ElToApps/ATTRIBUTION.md" "$d/ElToApps-ATTRIBUTION.md"
  cp "$R/icons/theme/ElToApps/ATTRIBUTION-v10-themes.md" "$d/ElToApps-ATTRIBUTION-v10-themes.md"
  cp "$R/icons/theme/ElToApps/LICENSE-GPL-3.0.txt" "$d/ElToApps-LICENSE-GPL-3.0.txt"
  cp -r "$R/icons/source/." "$d/icons-source/"
  cp "$R/icons/trail-sidebar/ATTRIBUTION.md" "$d/TrailSidebar-ATTRIBUTION.md"
  cp "$R/icons/trail-sidebar/LICENSE-GPL-3.0.txt" "$d/TrailSidebar-LICENSE-GPL-3.0.txt"
  cp -r "$R/icons/dock/gnome/LICENSES" "$d/gnome-icons-LICENSES" 2>/dev/null || true
  # Arch packages never reference /usr/local: point every ElTo command at /usr/bin
  grep -rIl '/usr/local/bin/elto' "$P/opt" "$P/usr" "$P/etc" 2>/dev/null | while read -r f; do
    sed -i 's|/usr/local/bin/elto|/usr/bin/elto|g' "$f"
  done
  return 0
}

# elto_package_plymouth TREE PKGDIR : theme files only. Activating it (initramfs hook, kernel
# arguments) is the user's step; see docs/packaging/README.md.
elto_package_plymouth() {
  local R=$1 P=$2
  install -d "$P/usr/share/plymouth/themes/elto"
  cp -r "$R"/plymouth/elto/. "$P/usr/share/plymouth/themes/elto/"
  install -Dm644 "$R/LICENSE" "$P/usr/share/licenses/elto-plymouth/LICENSE"
}
