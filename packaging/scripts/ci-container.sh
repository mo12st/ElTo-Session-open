#!/bin/bash
# Runs INSIDE a fresh archlinux container (root). Mounts: /src (repo checkout, read-only), /out (results).
# Env: ELTO_CHANNEL (testing|stable). Builds as an unprivileged user, then tests install/upgrade/remove and drift.
# This is an isolated fresh Arch container per run, not devtools' makechrootpkg (needs nspawn). Not real hardware, not a booted session.
# Every stage is timestamped and has a timeout, and nothing may read stdin, so a hang shows where it happened.
set -euo pipefail
exec </dev/null
CH=${ELTO_CHANNEL:-testing}
T0=$(date +%s)
stage() { echo "[+$(( $(date +%s) - T0 ))s $(date +%T)] == $*"; }
grep -q '^DisableSandbox' /etc/pacman.conf || sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
stage "pacman -Syu base tools"
timeout 600 pacman -Syu --noconfirm --needed base-devel git sudo namcap libarchive util-linux 2>&1 | tail -5 || { sed -i '/^DisableSandbox/d' /etc/pacman.conf; timeout 600 pacman -Syu --noconfirm --needed base-devel git sudo namcap libarchive util-linux 2>&1 | tail -5; }
stage "users, copy tree"
useradd -m builder; echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
cp -a /src /build; chown -R builder /build; mkdir -p /out/new /out/old /out/logs; chown -R builder /out
su builder -c "git config --global --add safe.directory '*'"
build() { # $1 = pkgrel, $2 = dest
  stage "makepkg pkgrel=$1 (log: /out/logs/makepkg-$1.log)"
  timeout 1500 su builder -c "cd /build/packaging/arch && ELTO_CHANNEL=$CH ELTO_PKGREL=$1 PKGDEST=$2 makepkg -sCf --noconfirm --nocheck" > "/out/logs/makepkg-$1.log" 2>&1 || { tail -60 "/out/logs/makepkg-$1.log"; exit 1; }
  tail -3 "/out/logs/makepkg-$1.log"
}
build 0 /out/old; build 1 /out/new
ls -l /out/new /out/old
stage "namcap (informational)"; for p in /out/new/*.pkg.tar.zst; do namcap "$p" 2>&1 | head -40 || true; done | tee /out/logs/namcap.log
stage "static package checks"
rm -rf /tmp/x; mkdir -p /tmp/x/s /tmp/x/p
bsdtar -xf /out/new/elto-session-[0-9]*.pkg.tar.zst -C /tmp/x/s; bsdtar -xf /out/new/elto-plymouth-[0-9]*.pkg.tar.zst -C /tmp/x/p
bash /build/packaging/scripts/check-package.sh /tmp/x/s /tmp/x/p | tee /out/logs/check-package.log
stage "lifecycle test"
timeout 1500 bash /build/packaging/scripts/install-test.sh /out/new /out/old 2>&1 | tee /out/logs/install-test.log
cd /out/new && sha256sum ./*.pkg.tar.zst > SHA256SUMS; cd /
if [ "$CH" = stable ]; then stage "drift check skipped for stable (recipe-commit install.sh is not the tagged tree; it ran on that commit in testing)"
else stage "drift vs session/install.sh"; timeout 900 bash /build/packaging/scripts/drift-check.sh /out/new /build 2>&1 | tee /out/logs/drift-check.log; fi
stage "done"
