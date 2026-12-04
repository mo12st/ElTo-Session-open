#!/bin/bash
# Run as root in a THROWAWAY Arch container with the ElTo packages already built into $1 (dir of *.pkg.tar.zst)
# and the source tree at $2 (default: repo root). Compares what session/install.sh creates with what the
# elto-session + elto-plymouth packages contain. Differences must be in packaging/arch/drift-allowlist.txt.
set -euo pipefail
PK=${1:?package dir}; R=${2:-$(cd "$(dirname "$0")/../.." && pwd)}
snap() { find / -xdev \( -path /proc -o -path /sys -o -path /dev -o -path /run -o -path /tmp -o -path /var/cache -o -path /var/lib/pacman -o -path /var/log -o -path "$R" -o -path /build \) -prune -o \( -type f -o -type l \) -print | sort; }
snap > /tmp/before.txt
# Docker bind-mounts /etc/hostname (and hosts, resolv.conf): install.sh cannot replace a mountpoint. Unmount them in a
# private mount namespace (needs --privileged, as iso.yml also uses); the host's files are not affected.
cat > /tmp/run-install.sh <<'INNER'
#!/bin/bash
for m in /etc/hostname /etc/hosts /etc/resolv.conf; do mountpoint -q "$m" && umount "$m"; done
exec bash "$1"
INNER
chmod +x /tmp/run-install.sh
if unshare -m true 2>/dev/null; then INSTALL=(unshare -m /tmp/run-install.sh "$R/session/install.sh")
else echo "WARN: cannot unshare; a /etc/hostname bind mount may make install.sh fail"; INSTALL=(bash "$R/session/install.sh"); fi
timeout 600 "${INSTALL[@]}" < /dev/null > /tmp/install.log 2>&1 || { tail -30 /tmp/install.log; echo "install.sh failed"; exit 1; }
snap > /tmp/after.txt
comm -13 /tmp/before.txt /tmp/after.txt | sed 's|^/usr/local/bin/|/usr/bin/|' | sort -u > /tmp/A.txt   # install.sh created
# files install.sh overwrote in place (identity files exist on the base image)
for f in /usr/lib/os-release /etc/hostname /etc/issue; do echo "$f"; done >> /tmp/A.txt; sort -u -o /tmp/A.txt /tmp/A.txt
# package content: list from the archives (no install needed)
for p in "$PK"/elto-session-*.pkg.tar.zst "$PK"/elto-plymouth-*.pkg.tar.zst; do bsdtar -tf "$p"; done | grep -v '/$' | grep -v '^\.' | sed 's|^|/|' | sort -u > /tmp/B.txt
allow() { grep -v '^#' "$R/packaging/arch/drift-allowlist.txt" | grep -v '^$'; }
filter() { while read -r p; do local m=0; while read -r g; do case "$p" in $g) m=1; break;; esac; done < <(allow); [ $m = 1 ] || echo "$p"; done; }
comm -23 /tmp/A.txt /tmp/B.txt | filter > /tmp/onlyA.txt
comm -13 /tmp/A.txt /tmp/B.txt | filter > /tmp/onlyB.txt
echo "install.sh creates $(wc -l < /tmp/A.txt) paths, packages contain $(wc -l < /tmp/B.txt)"
echo "--- only install.sh (not in package, not allowlisted) ---"; cat /tmp/onlyA.txt
echo "--- only package (not from install.sh, not allowlisted) ---"; cat /tmp/onlyB.txt
[ ! -s /tmp/onlyA.txt ] && [ ! -s /tmp/onlyB.txt ] && echo "DRIFT CHECK PASSED" || { echo "DRIFT CHECK FAILED"; exit 1; }
