#!/bin/bash
# Static checks on an extracted ElTo package tree.  Usage: check-package.sh ROOT [ROOT...]
# (ROOT = directory made with `bsdtar -xf pkg.pkg.tar.zst -C ROOT`, or a makepkg $pkgdir; roots are checked together.)
# Verifies what a successful compile does not: session registration, paths, permissions, referenced files.
set -u
fail=0
ok()  { printf 'ok   %s\n' "$1"; }
bad() { printf 'FAIL %s\n' "$1"; fail=1; }
find_in() { local r; for r in "$@"; do :; done; }
has() { local p=$1 r; for r in "${ROOTS[@]}"; do [ -e "$r$p" ] && { echo "$r$p"; return 0; }; done; return 1; }
ROOTS=("$@"); [ ${#ROOTS[@]} -gt 0 ] || { echo "usage: $0 ROOT..." >&2; exit 2; }

for s in elto recovery; do
  f=$(has /usr/share/wayland-sessions/$s.desktop) || { bad "wayland session entry $s.desktop missing"; continue; }
  ex=$(sed -n 's/^Exec=//p' "$f" | head -1 | awk '{print $1}')
  t=$(has "$ex") && [ -x "$t" ] && ok "$s.desktop Exec=$ex exists and is executable" || bad "$s.desktop Exec=$ex missing or not executable"
done
for R in "${ROOTS[@]}"; do
  n=$(find "$R/usr/local" "$R/home" "$R/root" "$R/tmp" 2>/dev/null | wc -l); [ "$n" = 0 ] || bad "$R ships files under /usr/local,/home,/root,/tmp"
  for p in /etc/hostname /etc/issue /etc/issue.net /etc/os-release /usr/lib/os-release; do [ -e "$R$p" ] && bad "$R ships host identity file $p"; done
  s=$(find "$R" -type f -perm /6000 2>/dev/null | wc -l); [ "$s" = 0 ] || bad "$R ships setuid/setgid files"
  w=$(find "$R" -type f -perm /0002 2>/dev/null | wc -l); [ "$w" = 0 ] || bad "$R ships world-writable files"
  l=$(grep -rIl '/usr/local/bin' "$R/opt" "$R/usr/bin" "$R/usr/share/wayland-sessions" "$R/usr/share/applications" "$R/usr/share/polkit-1" "$R/usr/share/dbus-1" "$R/etc" 2>/dev/null | head -5)
  [ -z "$l" ] || bad "leftover /usr/local/bin references: $l"
done
ok "no /usr/local, identity, setuid, world-writable files (or failures above)"
for R in "${ROOTS[@]}"; do
  for pol in "$R"/usr/share/polkit-1/actions/org.elto.*.policy; do
    [ -e "$pol" ] || continue
    sed -n 's/.*exec.path">\(.*\)<\/annotate>.*/\1/p' "$pol" | while read -r x; do
      t=$(has "$x") && [ -x "$t" ] && ok "polkit exec.path $x" || { bad "polkit exec.path $x missing/not executable ($(basename "$pol"))"; }
    done
  done
  for sv in "$R"/usr/share/dbus-1/services/*.service; do
    [ -e "$sv" ] || continue
    x=$(sed -n 's/^Exec=//p' "$sv" | awk '{print $1}'); t=$(has "$x") && [ -x "$t" ] && ok "dbus service Exec=$x" || bad "dbus service Exec=$x missing"
  done
  for sh in "$R"/usr/bin/*; do
    [ -f "$sh" ] || continue
    case "$(head -c 20 "$sh" | tr -d "\\0")" in '#!/bin/bash'*|'#!/usr/bin/env bash'*) bash -n "$sh" 2>/dev/null && ok "bash -n $(basename "$sh")" || bad "syntax error in $(basename "$sh")";; esac
  done
done
for f in /opt/elto-session/panel-widgets/elto-shell.qml /usr/share/plasma/shells/org.elto.shell/contents/lockscreen/LockScreen.qml /usr/share/sddm/themes/elto-qp /etc/sddm.conf.d/elto.conf; do
  has "$f" >/dev/null && ok "present $f" || bad "missing $f"
done
exit $fail
