#!/bin/bash
# Builds the linux-elto package (elto-kernel/ of the ref mounted at ./pr) with makepkg in an Arch container. No VM, no upload.
# Time-boxed to fit the 40 min job cap: reports how far the build got if it does not finish.
set -x
REPO=$PWD
sudo rm -rf /usr/share/dotnet /opt/ghc /usr/local/lib/android /opt/hostedtoolcache/CodeQL
df -h / /mnt | cat; nproc; free -m | head -2
sudo mkdir -p /mnt/work && sudo chmod 777 /mnt/work
cat > /tmp/kbuild.sh <<'EOS'
set -x
pacman -Syu --noconfirm base-devel git sudo bc cpio gettext libelf pahole perl python tar xz flex bison >/tmp/pac.log 2>&1; tail -2 /tmp/pac.log
useradd -m builder; echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/b
mkdir -p /work/pkg; cp /repo/elto-kernel/{PKGBUILD,linux-elto.preset,config-elto.fragment,config-elto-trim.fragment} /work/pkg/; chown -R builder /work/pkg
cd /work/pkg
( while sleep 240; do echo "progress: objs=$(find /work/pkg/src -name '*.o' 2>/dev/null | wc -l) $(date +%T)"; done ) &
su builder -c "cd /work/pkg && MAKEFLAGS=-j$(nproc) timeout 1900 makepkg -f --noconfirm --skippgpcheck > /work/makepkg.log 2>&1"; echo "makepkg rc=$?"
kill %1 2>/dev/null
tail -25 /work/makepkg.log | cut -c1-200
echo "objs=$(find /work/pkg/src -name '*.o' | wc -l)  c_files=$(find /work/pkg/src -name '*.c' | wc -l)"
ls -la /work/pkg/*.pkg.tar.* 2>&1
for f in /work/pkg/*.pkg.tar.*; do sha256sum $f; done 2>/dev/null
grep -E "^CONFIG_(DEBUG_INFO|LTO_|CC_OPTIMIZE|LOCALVERSION|DEFAULT_HOSTNAME|VIRTIO_BLK|VIRTIO_NET|SCHED_CLASS_EXT|KERNEL_ZSTD|MODULE_COMPRESS)" /work/pkg/src/*/.config 2>/dev/null | head -20
EOS
docker run --rm --privileged -v "$REPO/pr":/repo -v /mnt/work:/work -v /tmp/kbuild.sh:/kbuild.sh archlinux:latest bash /kbuild.sh 2>&1 | tail -n 120 | cut -c1-220
