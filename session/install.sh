#!/bin/bash
# Installs the ElTo session system-wide (run as root, from the repo root). CONCEPT / SPIKE.
set -e
R=$(cd "$(dirname "$0")/.." && pwd)
install -d /opt/elto-session
cp -r "$R/panel-widgets" "$R/wallpaper" "$R/wallpapers" "$R/palette" "$R/themes" "$R/icons" "$R/textures" /opt/elto-session/
# worlds manager, world tools and the optional wallpaper-engine bridge (Wallpaper.qml runs elto-worlds/elto-wallpaper-engine)
rm -rf /opt/elto-session/elto-worlds; cp -r "$R/elto-worlds" /opt/elto-session/elto-worlds; rm -rf /opt/elto-session/elto-worlds/tests
chmod 755 /opt/elto-session/elto-worlds/elto-wallpaper-engine /opt/elto-session/elto-worlds/elto-world
install -d /opt/elto-session/lock; cp -r "$R/lock/assets" /opt/elto-session/lock/
install -m644 "$R/session/elto-customize.desktop" /usr/share/applications/elto-customize.desktop
install -d /usr/share/icons/hicolor/scalable/apps
install -m644 "$R"/icons/apps/*.svg /usr/share/icons/hicolor/scalable/apps/
install -d /usr/share/pixmaps
install -m644 "$R"/icons/apps/*.svg /usr/share/pixmaps/
gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
install -m644 "$R/elto-worlds/elto-worlds.desktop" /usr/share/applications/elto-worlds.desktop
install -m755 "$R/session/elto-session" /usr/local/bin/elto-session
install -m644 "$R/session/elto.desktop" /usr/share/wayland-sessions/elto.desktop
(cd "$R/plugin/windowlist" && make >/dev/null && install -m755 elto-windowlist /usr/local/bin/elto-windowlist)
install -d /usr/share/aurorae/themes
cp -r "$R/aurorae/ElToClassic" /usr/share/aurorae/themes/
# login screen
install -d /usr/share/sddm/themes
cp -r "$R/spike/sddm/elto-classic" /usr/share/sddm/themes/
# lock screen greeter (kscreenlocker picks it from plasmashellrc ShellPackage)
D=/usr/share/plasma/shells/org.elto.shell; install -d $D/contents/lockscreen
cp "$R/lock/metadata.json" $D/; cp -r "$R/lock/LockScreen.qml" "$R/lock/Exec.qml" "$R/lock/assets" $D/contents/lockscreen/
# identity + system defaults (kdeglobals, kwinrc, plasmashellrc, mimeapps, sddm conf) live in elto-core/
# optional login splash launcher (Themes store splash, ksplashrc); no-op unless set
install -d /opt/elto-session/session; install -m755 "$R/session/elto-splash" /opt/elto-session/session/elto-splash
# welcome (first-run tour)
install -d /opt/elto-session/welcome
cp "$R/welcome/welcome.qml" "$R/welcome/LIcon.qml" "$R/welcome/elto-welcome-autostart.sh" /opt/elto-session/welcome/
chmod 755 /opt/elto-session/welcome/elto-welcome-autostart.sh
install -m644 "$R/welcome/elto-welcome.desktop" /usr/share/applications/elto-welcome.desktop
install -d /etc/xdg/autostart
install -m644 "$R/welcome/elto-welcome-autostart.desktop" /etc/xdg/autostart/elto-welcome-autostart.desktop
# elto-control (settings center)
install -d /opt/elto-session/elto-control
cp -rL "$R"/elto-control/*.qml "$R/elto-control/theme-tool.py" "$R/elto-control/i18n.json" "$R/elto-control/icons" /opt/elto-session/elto-control/
install -m755 "$R/elto-control/elto-control" /usr/local/bin/elto-control
install -m644 "$R/elto-control/elto-control.desktop" /usr/share/applications/elto-control.desktop
# Trail file browser: app + launchers. elto-core's mimeapps.list makes it the
# default for inode/directory, which only resolves once trail.desktop exists here.
install -d /opt/elto-session/elto-files
cp -rL "$R"/elto-files/* /opt/elto-session/elto-files/
install -m644 "$R/elto-files/trail.desktop" /usr/share/applications/trail.desktop
install -m644 "$R/elto-files/trail-computer.desktop" /usr/share/applications/trail-computer.desktop
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database /usr/share/applications || true
# polkit-agent-helper-1 must be setuid root or every password check fails ("needs to be setuid root").
# The stock Arch image ships it 0755 (VM-verified), so set it explicitly. Idempotent.
H=/usr/lib/polkit-1/polkit-agent-helper-1
if [ -e "$H" ]; then chown root:root "$H"; chmod 4755 "$H"; fi
# ElTo Discovery (store): launcher + Flathub verified_floss remote; skips cleanly if discover/flatpak are absent
bash "$R/elto-discovery/store/install.sh" || echo "elto-discovery: skipped"
bash "$R/elto-core/install.sh"
echo installed
