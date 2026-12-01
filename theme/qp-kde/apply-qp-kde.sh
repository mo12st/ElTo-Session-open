#!/bin/sh
# Apply the ElTo Quiet Precision look to KDE apps for the current user. Copies data files and writes kdeglobals keys. Runs nothing from the theme.
# Usage: apply-qp-kde.sh [light|dark]     Undo: apply-qp-kde.sh --remove   (restores the values saved in ~/.config/elto/qp-kde-prev)
set -e
D=$(dirname "$0"); MODE=${1:-light}
CS=ElToQP; [ "$MODE" = dark ] && CS=ElToQPDark
G=$HOME/.config/kdeglobals; P=$HOME/.config/elto/qp-kde-prev
KW=kwriteconfig6; KR=kreadconfig6
if [ "$1" = "--remove" ]; then
  [ -f "$P" ] || { echo "nothing to restore"; exit 0; }
  . "$P"
  [ -n "$prev_scheme" ] && $KW --file kdeglobals --group General --key ColorScheme "$prev_scheme" || $KW --file kdeglobals --group General --key ColorScheme --delete
  [ -n "$prev_icons" ] && $KW --file kdeglobals --group Icons --key Theme "$prev_icons" || $KW --file kdeglobals --group Icons --key Theme --delete
  for k in font menuFont toolBarFont smallestReadableFont fixed; do eval v=\$prev_$k
    [ -n "$v" ] && $KW --file kdeglobals --group General --key $k "$v" || $KW --file kdeglobals --group General --key $k --delete; done
  rm -f "$HOME/.local/share/color-schemes/ElToQP.colors" "$HOME/.local/share/color-schemes/ElToQPDark.colors"; rm -rf "$HOME/.local/share/icons/ElToLucide"; rm -f "$P"
  echo "removed (look deactivated, nothing else changed)"; exit 0
fi
mkdir -p "$HOME/.config/elto" "$HOME/.local/share/color-schemes" "$HOME/.local/share/icons"
if [ ! -f "$P" ]; then
  { echo "prev_scheme='$($KR --file kdeglobals --group General --key ColorScheme)'"
    echo "prev_icons='$($KR --file kdeglobals --group Icons --key Theme)'"
    for k in font menuFont toolBarFont smallestReadableFont fixed; do echo "prev_$k='$($KR --file kdeglobals --group General --key $k)'"; done; } > "$P"
fi
cp "$D/ElToQP.colors" "$D/ElToQPDark.colors" "$HOME/.local/share/color-schemes/"
rm -rf "$HOME/.local/share/icons/ElToLucide"; cp -r "$D/ElToLucide" "$HOME/.local/share/icons/"
$KW --file kdeglobals --group General --key ColorScheme "$CS"
$KW --file kdeglobals --group Icons --key Theme ElToLucide
for k in font menuFont toolBarFont smallestReadableFont fixed; do
  v=$(grep "^$k=" "$D/kdeglobals.qp" | head -1 | cut -d= -f2-); $KW --file kdeglobals --group General --key $k "$v"; done
echo "applied $CS + ElToLucide + IBM Plex. Restart open KDE apps to see it."
