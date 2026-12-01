#!/bin/sh
# Install-time guard: every local file the lock screen QML refers to (import "x.js", Qt.resolvedUrl("assets/...") with a
# fixed name) must exist in the installed lockscreen dir. A missing one makes kscreenlocker silently fall back to the
# stock locker, so a gap fails the install loudly instead. Usage: check-lock-files.sh [installed-dir]
D=${1:-/usr/share/plasma/shells/org.elto.shell/contents/lockscreen}
fail=0
for f in $(grep -oE 'import "[^"]+"' "$D/LockScreen.qml" | sed 's/import "//; s/"$//'); do
  [ -e "$D/$f" ] || { echo "LOCKGUARD missing import: $f"; fail=1; }
done
for f in $(grep -oE 'resolvedUrl\("[^"+]+"\)' "$D/LockScreen.qml" | sed 's/resolvedUrl("//; s/")$//'); do
  [ -e "$D/$f" ] || { echo "LOCKGUARD missing file: $f"; fail=1; }
done
for t in light dark; do for n in qp-lock; do [ -e "$D/assets/$n-$t.svg" ] || { echo "LOCKGUARD missing wallpaper: $n-$t.svg"; fail=1; }; done; done
for i in moon restart power lock music play pause skip-forward skip-back; do for t in light dark; do
  [ -e "$D/assets/icons/$i-$t.svg" ] || { echo "LOCKGUARD missing icon: $i-$t.svg"; fail=1; }; done; done
[ -e "$D/Exec.qml" ] || { echo "LOCKGUARD missing Exec.qml"; fail=1; }
[ $fail = 0 ] && echo "LOCKGUARD ok" || echo "LOCKGUARD FAILED: the stock locker would show instead of the ElTo lock screen"
exit $fail
