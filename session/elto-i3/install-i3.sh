#!/bin/bash
# Installs the ElTo i3 session entry and files. Optional; does not touch the default KDE/KWin ElTo session. Run as root.
set -e
R="$(cd "$(dirname "$0")/.." && pwd)"
install -d /opt/elto-session/elto-i3 /usr/share/xsessions
cp "$R"/elto-i3/{i3.conf,picom.conf,wallpaper.png,start-extras.sh,install-zenith.sh,NOTICE-zenith.md,deps.txt} /opt/elto-session/elto-i3/
chmod +x /opt/elto-session/elto-i3/*.sh
install -m755 "$R/elto-i3/elto-i3-session" /usr/local/bin/elto-i3-session
install -m644 "$R/elto-i3/elto-i3.desktop" /usr/share/xsessions/elto-i3.desktop
echo "ElTo i3 session entry installed (SDDM lists it from /usr/share/xsessions)"
