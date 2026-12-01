#!/bin/bash
# Installs zenith-shell (https://github.com/amansxcalibur/zenith-shell, AGPL-3.0) UNMODIFIED at a pinned
# commit into /opt/zenith-shell with its own venv. Run as root. This script does not run zenith's own installer.
set -e
PIN=d9284877fa1ae345698754f15ef91ae5e224a464
D=/opt/zenith-shell
pacman -S --noconfirm --needed git python python-pip python-gobject gtk3 cairo gobject-introspection libnotify \
  libnm networkmanager gnome-bluetooth-3.0 bluez upower libappindicator-gtk3 gtk-layer-shell base-devel meson ninja pkgconf python-setuptools picom i3-wm xterm feh playerctl xorg-server xorg-xinit xorg-xrandr xorg-xsetroot xdotool 2>&1 | tail -3
[ -d $D/.git ] || git clone https://github.com/amansxcalibur/zenith-shell $D
git -C $D fetch -q origin "$PIN" 2>/dev/null || git -C $D fetch -q origin
git -C $D checkout -q "$PIN"
python -m venv --system-site-packages $D/venv
$D/venv/bin/pip install -q -r $D/requirements.txt
install -d /usr/share/licenses/elto-i3
cp /opt/elto-session/elto-i3/NOTICE-zenith.md /usr/share/licenses/elto-i3/
echo "zenith-shell $PIN installed in $D"
