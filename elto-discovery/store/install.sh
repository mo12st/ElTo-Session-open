#!/bin/bash
# ElTo Discovery (store) installer. Run as root from the repo root.
# KDE Discover, Flatpak backend only, Flathub limited to the verified_floss subset.
# Safe to re-run. Does nothing harmful if discover/flatpak are not installed yet.
set -euo pipefail
R=$(cd "$(dirname "$0")/../.." && pwd)
D="$R/elto-discovery/store"

if command -v plasma-discover >/dev/null 2>&1; then
  install -m644 "$D/elto-discovery.desktop" /usr/share/applications/elto-discovery.desktop
  echo "elto-discovery: launcher installed"
else
  echo "elto-discovery: plasma-discover not installed (package 'discover'), launcher skipped"
fi

if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-add --if-not-exists --subset=verified_floss flathub https://flathub.org/repo/flathub.flatpakrepo \
    && flatpak remote-modify --subset=verified_floss flathub \
    && echo "elto-discovery: flathub remote ready (subset verified_floss)" \
    || echo "elto-discovery: could not add flathub remote (offline?), rerun this script later"
else
  echo "elto-discovery: flatpak not installed, remote skipped"
fi
