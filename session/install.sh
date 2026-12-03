#!/bin/bash
# Installs the ElTo session system-wide (run as root, from the repo root). CONCEPT / SPIKE.
set -e
R=$(cd "$(dirname "$0")/.." && pwd)
install -d /opt/elto-session
cp -r "$R/panel-widgets" "$R/wallpaper" "$R/wallpapers" "$R/palette" "$R/themes" "$R/icons" "$R/textures" /opt/elto-session/
# worlds manager, world tools and the optional wallpaper-engine bridge (Wallpaper.qml runs elto-worlds/elto-wallpaper-engine)
rm -rf /opt/elto-session/elto-worlds; cp -r "$R/elto-worlds" /opt/elto-session/elto-worlds; rm -rf /opt/elto-session/elto-worlds/tests
chmod 755 /opt/elto-session/elto-worlds/elto-wallpaper-engine /opt/elto-session/elto-worlds/elto-world
# Legacy Hardware Mode (probe + effect reduction + X11 handover), sourced by elto-session
rm -rf /opt/elto-session/elto-legacy; cp -r "$R/elto-legacy" /opt/elto-session/elto-legacy; rm -rf /opt/elto-session/elto-legacy/tests; chmod 755 /opt/elto-session/elto-legacy/elto-hwprobe /opt/elto-session/elto-legacy/elto-legacy-apply
install -d /opt/elto-session/lock; cp -r "$R/lock/assets" /opt/elto-session/lock/
rm -f /usr/share/applications/elto-customize.desktop  # Customize entry removed (owner request)
install -d /usr/share/icons/hicolor/scalable/apps
install -m644 "$R"/icons/apps/*.svg /usr/share/icons/hicolor/scalable/apps/
install -d /usr/share/pixmaps
install -m644 "$R"/icons/apps/*.svg /usr/share/pixmaps/
gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
# ElTo app icon theme (v9): theme dir plus alias links so dock/launcher names (kate, foot, firefox, ...) resolve to it
install -d /usr/share/icons/ElToApps
cp -r "$R/icons/theme/ElToApps/." /usr/share/icons/ElToApps/
while read -r from to; do
  case "$from" in ''|\#*) continue ;; esac
  for d in /usr/share/icons/ElToApps/*/apps; do
    ext=png; [ "${d#*/scalable/}" != "$d" ] && ext=svg
    [ -e "$d/$to.$ext" ] && ln -sf "$to.$ext" "$d/$from.$ext"
  done
done < "$R/icons/theme/ElToApps/aliases.txt"
install -d /usr/share/licenses/elto-session
cp "$R/icons/theme/ElToApps/ATTRIBUTION.md" /usr/share/licenses/elto-session/ElToApps-ATTRIBUTION.md
cp "$R/icons/theme/ElToApps/ATTRIBUTION-v10-themes.md" /usr/share/licenses/elto-session/ElToApps-ATTRIBUTION-v10-themes.md
cp "$R/icons/theme/ElToApps/LICENSE-GPL-3.0.txt" /usr/share/licenses/elto-session/ElToApps-LICENSE-GPL-3.0.txt
install -d /usr/share/licenses/elto-session/icons-source
cp -r "$R/icons/source/." /usr/share/licenses/elto-session/icons-source/
cp "$R/icons/trail-sidebar/ATTRIBUTION.md" /usr/share/licenses/elto-session/TrailSidebar-ATTRIBUTION.md
cp "$R/icons/trail-sidebar/LICENSE-GPL-3.0.txt" /usr/share/licenses/elto-session/TrailSidebar-LICENSE-GPL-3.0.txt
gtk-update-icon-cache -q -t -f /usr/share/icons/ElToApps >/dev/null 2>&1 || true
install -m644 "$R/elto-worlds/elto-worlds.desktop" /usr/share/applications/elto-worlds.desktop
install -m755 "$R/session/elto-session" /usr/local/bin/elto-session
install -m644 "$R/session/elto.desktop" /usr/share/wayland-sessions/elto.desktop
install -d /usr/lib/elto /usr/share/polkit-1/actions; install -m755 "$R"/session/polkit/elto-priv-* /usr/lib/elto/; install -m644 "$R/session/polkit/org.elto.system.policy" /usr/share/polkit-1/actions/org.elto.system.policy
install -m755 "$R/session/elto-recovery" /usr/local/bin/elto-recovery
install -m644 "$R/session/recovery.desktop" /usr/share/wayland-sessions/recovery.desktop
# taskbar backend: Waybar (default) or the ElTo dock taskbar; Waybar itself is the distro package (lists/10-session.packages)
rm -rf /opt/elto-session/taskbar; cp -r "$R/taskbar" /opt/elto-session/taskbar; rm -f /opt/elto-session/taskbar/test_waybar_gen.py; chmod 755 /opt/elto-session/taskbar/elto-taskbar-backend /opt/elto-session/taskbar/bridge.py
if command -v make >/dev/null 2>&1; then
  (cd "$R/plugin/windowlist" && make >/dev/null && install -m755 elto-windowlist /usr/local/bin/elto-windowlist) \
    || echo "install.sh: elto-windowlist build failed - continuing without it"
else
  echo "install.sh: 'make' not found - skipping elto-windowlist build (install base-devel to build it)"
fi
install -d /usr/share/color-schemes
install -m644 "$R/theme/qp-kde/ElToQP.colors" "$R/theme/qp-kde/ElToQPDark.colors" /usr/share/color-schemes/
install -m755 "$R/session/elto-deco-theme" /usr/local/bin/elto-deco-theme
install -d /usr/share/aurorae/themes
cp -r "$R/aurorae/ElToClassic" "$R/aurorae/ElToQP" "$R/aurorae/ElToQPDark" /usr/share/aurorae/themes/
# login screen
install -d /usr/share/sddm/themes
cp -r "$R/spike/sddm/elto-classic" /usr/share/sddm/themes/
cp -r "$R/spike/sddm/elto-qp" /usr/share/sddm/themes/   # active greeter (elto.conf Current=elto-qp); elto-classic stays installed as the fallback
# lock screen greeter (kscreenlocker picks it from plasmashellrc ShellPackage)
D=/usr/share/plasma/shells/org.elto.shell; install -d $D/contents/lockscreen
cp "$R/lock/metadata.json" $D/; cp -r "$R/lock/LockScreen.qml" "$R/lock/Exec.qml" "$R/lock/hijri.js" "$R/lock/assets" $D/contents/lockscreen/
sh "$R/session/check-lock-files.sh" "$D/contents/lockscreen" || { echo "install aborted: lock screen files incomplete"; exit 1; }
# identity + system defaults (kdeglobals, kwinrc, plasmashellrc, mimeapps, sddm conf) live in elto-core/
# optional login splash launcher (Themes store splash, ksplashrc); no-op unless set
install -d /opt/elto-session/session; install -m755 "$R/session/elto-splash" /opt/elto-session/session/elto-splash; install -m755 "$R/session/elto-supervise" /opt/elto-session/session/elto-supervise
# welcome (first-run tour)
install -d /opt/elto-session/welcome
cp "$R/welcome/welcome.qml" "$R/welcome/LIcon.qml" "$R/welcome/apps.json" "$R/welcome/support.json" "$R/welcome/elto-welcome-autostart.sh" /opt/elto-session/welcome/
install -d /opt/elto-session/i18n; cp "$R"/i18n/*.json /opt/elto-session/i18n/
rm -rf /opt/elto-session/welcome/app-icons; cp -r "$R/welcome/app-icons" /opt/elto-session/welcome/app-icons
chmod 755 /opt/elto-session/welcome/elto-welcome-autostart.sh
install -m644 "$R/welcome/elto-welcome.desktop" /usr/share/applications/elto-welcome.desktop
install -d /etc/xdg/autostart
install -m644 "$R/welcome/elto-welcome-autostart.desktop" /etc/xdg/autostart/elto-welcome-autostart.desktop
# elto-control (settings center)
install -d /opt/elto-session/elto-control
cp -rL "$R"/elto-control/*.qml "$R/elto-control/theme-tool.py" "$R/elto-control/elto-update" "$R/elto-control/i18n.json" "$R/elto-control/settings-map.json" "$R/elto-control/icons-manifest.json" "$R/elto-control/icons" /opt/elto-session/elto-control/
rm -rf /opt/elto-session/elto-control/backup; cp -r "$R/elto-control/backup" /opt/elto-session/elto-control/backup; chmod 755 /opt/elto-session/elto-control/backup/elto-backup
install -m755 "$R/elto-control/elto-control" /usr/local/bin/elto-control
install -m644 "$R/elto-control/elto-control.desktop" /usr/share/applications/elto-control.desktop
install -Dm644 "$R/elto-control/org.elto.Control.service" /usr/share/dbus-1/services/org.elto.Control.service
install -d /usr/share/kwin/scripts/elto-shortcuts; cp -r "$R/elto-control/kwin-shortcuts/." /usr/share/kwin/scripts/elto-shortcuts/
# Trail file browser: app + launchers. elto-core's mimeapps.list makes it the
# default for inode/directory, which only resolves once trail.desktop exists here.
install -d /opt/elto-session/elto-files
cp -rL "$R"/elto-files/* /opt/elto-session/elto-files/
install -m644 "$R/elto-files/trail.desktop" /usr/share/applications/trail.desktop
install -m644 "$R/elto-files/trail-computer.desktop" /usr/share/applications/trail-computer.desktop
# Trail is the only file app in the launcher: hide Dolphin by shadowing its entry in
# /usr/local/share/applications (searched before /usr/share). Package file stays untouched.
install -d /usr/local/share/applications
for d in org.kde.dolphin org.kde.dolphinsu; do
  if [ -f /usr/share/applications/$d.desktop ]; then
    sed '/^NoDisplay=/d;/^Hidden=/d' /usr/share/applications/$d.desktop | sed '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true/' > /usr/local/share/applications/$d.desktop
  fi
done
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database /usr/share/applications || true
# polkit-agent-helper-1 must be setuid root or every password check fails ("needs to be setuid root").
# The stock Arch image ships it 0755 (VM-verified), so set it explicitly. Idempotent.
H=/usr/lib/polkit-1/polkit-agent-helper-1
if [ -e "$H" ]; then chown root:root "$H"; chmod 4755 "$H"; fi
# ElTo Discovery (store): launcher + Flathub verified_floss remote; skips cleanly if discover/flatpak are absent
bash "$R/elto-discovery/store/install.sh" || echo "elto-discovery: skipped"

# Plymouth boot splash (ElTo). No-op unless the plymouth package is installed.
# Idempotent; originals backed up once. Rollback: plymouth/README.md
if command -v plymouth-set-default-theme >/dev/null 2>&1; then
  install -d /usr/share/plymouth/themes/elto
  cp -r "$R"/plymouth/elto/. /usr/share/plymouth/themes/elto/
  for f in /etc/mkinitcpio.conf /etc/default/grub; do [ -e "$f" ] && [ ! -e "$f.elto-bak" ] && cp -p "$f" "$f.elto-bak"; done
  if [ -f /etc/mkinitcpio.conf ] && ! grep -Eq '^HOOKS=.*[( ]plymouth[ )]' /etc/mkinitcpio.conf; then
    # after udev (Arch default); if the system already uses systemd hooks, after systemd. Hooks are never switched.
    if grep -Eq '^HOOKS=.* udev ' /etc/mkinitcpio.conf; then sed -i -E '/^HOOKS=/ s/ udev / udev plymouth /' /etc/mkinitcpio.conf
    else sed -i -E '/^HOOKS=/ s/ systemd / systemd plymouth /' /etc/mkinitcpio.conf; fi
  fi
  if [ -f /etc/default/grub ]; then
    grep -Eq '^GRUB_CMDLINE_LINUX_DEFAULT=.*splash' /etc/default/grub || \
      sed -i -E '/^GRUB_CMDLINE_LINUX_DEFAULT=/ s/"$/ quiet splash"/' /etc/default/grub
  fi
  plymouth-set-default-theme -R elto || echo "plymouth: theme set failed (boot unaffected)"
  command -v grub-mkconfig >/dev/null 2>&1 && [ -d /boot/grub ] && grub-mkconfig -o /boot/grub/grub.cfg 2>&1 | tail -1 || true
fi
# plasma-workspace is installed (dependency chain of plasma-integration) but plasmashell must never start: mask its user unit
install -d /etc/systemd/user; ln -sf /dev/null /etc/systemd/user/plasma-plasmashell.service
install -m755 "$R/session/check-no-plasmashell.sh" /usr/local/bin/elto-check-no-plasmashell
bash "$R/elto-core/install.sh"
# ElTo Snapshots (Guardian Phase 3): CLI + GUI + polkit policy. Its setup step
# no-ops off btrfs, so this is safe in the ISO staging chroot; the real snapper
# configuration happens in the Calamares post step on the installed system.
bash "$R/elto-guardian/snapshots/install.sh" || echo "elto-snapshots: skipped"
echo installed
# license notices (ElTo is GPL-3.0-or-later; copyright Mostafa Helal; third-party licenses kept)
install -d /usr/share/licenses/elto-session
for f in LICENSE NOTICE THIRD-PARTY-LICENSES.md CREDITS.md; do [ -f "$R/$f" ] && install -m644 "$R/$f" /usr/share/licenses/elto-session/$f; done
cp -r "$R/icons/dock/gnome/LICENSES" /usr/share/licenses/elto-session/gnome-icons-LICENSES 2>/dev/null || true
