#!/usr/bin/env bash
# Installs ElTo Snapshots (Guardian Phase 3) system-wide.
# Run as root, from the repo root:  sudo ./elto-guardian/snapshots/install.sh
#
# What it installs (and nothing else):
#   /usr/local/bin/elto-snapshots                          the snapshot command
#   /usr/local/bin/elto-snapshots-gui                      GUI launcher (Quickshell)
#   /opt/elto-session/elto-snapshots/                      GUI QML + i18n
#   /usr/share/applications/elto-snapshots.desktop         menu entry
#   /usr/share/icons/hicolor/scalable/apps/elto-snapshots.svg  icon (original ElTo art)
#   /usr/share/polkit-1/actions/org.elto.snapshots.policy  pkexec policy
#   /usr/share/elto/snapshots/snapper-root.conf            tuned snapper policy
#
# Afterwards it runs `elto-snapshots setup`, which is a graceful no-op when
# the root filesystem is not btrfs (e.g. the ISO staging chroot); on the
# installed btrfs system the Calamares post step runs it again.
#
# Reversible: sudo ./elto-guardian/snapshots/install.sh --uninstall
set -e

R=$(cd "$(dirname "$0")" && pwd)

if [ "$(id -u)" -ne 0 ]; then
    echo "elto-snapshots install: run as root (sudo $0)" >&2
    exit 1
fi

if [ "${1:-}" = "--uninstall" ]; then
    rm -f /usr/local/bin/elto-snapshots /usr/local/bin/elto-snapshots-gui
    rm -rf /opt/elto-session/elto-snapshots
    rm -f /usr/share/applications/elto-snapshots.desktop
    rm -f /usr/share/icons/hicolor/scalable/apps/elto-snapshots.svg
    rm -f /usr/share/polkit-1/actions/org.elto.snapshots.policy
    rm -rf /usr/share/elto/snapshots
    echo "elto-snapshots: removed."
    echo "Note: the snapper config, existing snapshots and enabled services were"
    echo "      left untouched. To fully revert: systemctl disable grub-btrfsd"
    echo "      snapper-cleanup.timer; rm /etc/snapper/configs/root*"
    exit 0
fi

install -m755 "$R/elto-snapshots" /usr/local/bin/elto-snapshots

install -d /opt/elto-session/elto-snapshots
cp "$R"/gui/*.qml "$R/gui/i18n.json" /opt/elto-session/elto-snapshots/
install -m755 "$R/gui/elto-snapshots-gui" /usr/local/bin/elto-snapshots-gui
install -m644 "$R/gui/elto-snapshots.desktop" /usr/share/applications/elto-snapshots.desktop

install -d /usr/share/icons/hicolor/scalable/apps
install -m644 "$R/gui/elto-snapshots.svg" /usr/share/icons/hicolor/scalable/apps/elto-snapshots.svg

install -d /usr/share/polkit-1/actions
install -m644 "$R/polkit/org.elto.snapshots.policy" /usr/share/polkit-1/actions/org.elto.snapshots.policy

install -d /usr/share/elto/snapshots
install -m644 "$R/config/snapper-root.conf" /usr/share/elto/snapshots/snapper-root.conf

# Configure on a real btrfs install; skip cleanly elsewhere (staging chroot).
/usr/local/bin/elto-snapshots setup --quiet || true

echo "elto-snapshots: installed."
echo "  - GUI: 'ElTo Snapshots' in the menu (or: elto-snapshots-gui)"
echo "  - CLI: elto-snapshots status|list|create|rollback"
echo "  - boot: GRUB shows an 'ElTo snapshots' submenu (grub-btrfs)"
