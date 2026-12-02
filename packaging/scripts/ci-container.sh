#!/bin/bash
# Runs INSIDE a fresh archlinux container (root). Mounts: /src (repo checkout, read-only), /out (results).
# Env: ELTO_CHANNEL (testing|stable). Builds as an unprivileged user, then tests install/upgrade/remove and drift.
# This is an isolated fresh Arch container per run, not devtools' makechrootpkg (needs nspawn). Not real hardware, not a booted session.
set -euo pipefail
CH=${ELTO_CHANNEL:-testing}
grep -q '^DisableSandbox' /etc/pacman.conf || sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
pacman -Sy --noconfirm >/dev/null 2>&1 || sed -i '/^DisableSandbox/d' /etc/pacman.conf
pacman -Syu --noconfirm --needed base-devel git sudo namcap libarchive >/dev/null
useradd -m builder; echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
cp -a /src /build; chown -R builder /build; mkdir -p /out/new /out/old /out/logs; chown -R builder /out
su builder -c "git config --global --add safe.directory '*'"
build() { # $1 = pkgrel, $2 = dest
  su builder -c "cd /build/packaging/arch && ELTO_CHANNEL=$CH ELTO_PKGREL=$1 PKGDEST=$2 makepkg -sCf --noconfirm --nocheck" > "/out/logs/makepkg-$1.log" 2>&1 || { tail -60 "/out/logs/makepkg-$1.log"; exit 1; }
}
build 0 /out/old; build 1 /out/new
ls -l /out/new /out/old
echo "== namcap (informational) =="; for p in /out/new/*.pkg.tar.zst; do namcap "$p" 2>&1 | head -40 || true; done | tee /out/logs/namcap.log
echo "== static package checks =="
rm -rf /tmp/x; mkdir -p /tmp/x/s /tmp/x/p
bsdtar -xf /out/new/elto-session-[0-9]*.pkg.tar.zst -C /tmp/x/s; bsdtar -xf /out/new/elto-plymouth-[0-9]*.pkg.tar.zst -C /tmp/x/p
bash /build/packaging/scripts/check-package.sh /tmp/x/s /tmp/x/p | tee /out/logs/check-package.log
echo "== lifecycle test =="
bash /build/packaging/scripts/install-test.sh /out/new /out/old 2>&1 | tee /out/logs/install-test.log
if [ "$CH" = stable ]; then echo "drift check skipped for stable (install.sh of the recipe commit is not the tagged tree; it already ran on that commit in testing)"
else echo "== drift vs session/install.sh =="; bash /build/packaging/scripts/drift-check.sh /out/new /build 2>&1 | tee /out/logs/drift-check.log; fi
cd /out/new && sha256sum ./*.pkg.tar.zst > SHA256SUMS
