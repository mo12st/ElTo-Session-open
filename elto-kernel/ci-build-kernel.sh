#!/bin/bash
# SPDX-FileCopyrightText: 2026 mo12st
# SPDX-License-Identifier: GPL-3.0-or-later
# Build the CachyOS kernel source with the upstream config, changing only branding. Nothing is uploaded.
set -x
REPO=$PWD
sudo mkdir -p /mnt/work && sudo chmod 777 /mnt/work
cat > /tmp/kb.sh <<'EOP'
set -x
START=$(date +%s)
stamp() { echo "TIMING $1 +$(( $(date +%s) - START ))s"; }
pacman -Syu --noconfirm base-devel git bc cpio gettext libelf pahole perl python tar xz flex bison wget clang llvm lld zstd openssl >/tmp/pac.log 2>&1 || tail -20 /tmp/pac.log
stamp deps
cd /work
TAG=cachyos-7.3.6-3
wget -q "https://github.com/CachyOS/linux/releases/download/$TAG/$TAG.tar.gz"
wget -q -O cfg.upstream https://raw.githubusercontent.com/CachyOS/linux-cachyos/25259ced6c7c8c68796d2a47d98cafb96ccdd603/linux-cachyos/config
echo "e82ccb70388414378ccb559fb6aa5bea525127c89ceb01b75d4b3ab960049893  $TAG.tar.gz" | sha256sum -c - || exit 1
echo "32b3c2004bf8640a1a280f0ceeab7a434765eb4d246cb81911ecff112dde6f50  cfg.upstream" | sha256sum -c - || exit 1
tar xf $TAG.tar.gz; cd $TAG
cp ../cfg.upstream .config
export KBUILD_BUILD_USER=elto KBUILD_BUILD_HOST=elto
# ElTo branding fragment (elto-kernel/config-elto.fragment): LOCALVERSION, DEFAULT_HOSTNAME, virtio built in
./scripts/kconfig/merge_config.sh -m .config /repo/elto-kernel/config-elto.fragment >/dev/null 2>&1
make LLVM=1 LLVM_IAS=1 olddefconfig
# config diff vs upstream, every line
diff <(grep -E '^(CONFIG_|# CONFIG_)' ../cfg.upstream | sort) <(grep -E '^(CONFIG_|# CONFIG_)' .config | sort) > /work/config.diff; echo "CONFIG_DIFF_LINES $(wc -l < /work/config.diff)"; echo "== config diff vs upstream"; cat /work/config.diff | head -120
grep -E '^CONFIG_(X86_64_VERSION|GENERIC_CPU|LTO_CLANG_THIN|LOCALVERSION|DEFAULT_HOSTNAME|CC_VERSION_TEXT)' .config
stamp configured
make LLVM=1 LLVM_IAS=1 -j4 bzImage modules > /work/make.log 2>&1; RC=$?
stamp "built rc=$RC"; tail -5 /work/make.log
[ $RC = 0 ] || { grep -a -E "error|Error" /work/make.log | head -20; exit 1; }
KV=$(make -s LLVM=1 kernelrelease); echo "KERNELRELEASE=$KV"
mkdir -p /work/out/usr/lib/modules; make LLVM=1 -j4 INSTALL_MOD_PATH=/work/out INSTALL_MOD_STRIP=1 modules_install > /work/modinst.log 2>&1; stamp modules_installed
rm -f /work/out/usr/lib/modules/$KV/build /work/out/lib/modules/$KV/build 2>/dev/null
install -Dm644 arch/x86/boot/bzImage /work/out/boot/vmlinuz-linux-elto; cp arch/x86/boot/bzImage /work/vmlinuz-elto
cp .config /work/config.final
(cd /work/out && tar --zstd -cf /work/linux-elto-tree.tar.zst .); ls -la /work/linux-elto-tree.tar.zst /work/vmlinuz-elto; sha256sum /work/linux-elto-tree.tar.zst /work/vmlinuz-elto
echo "== remaining cachy strings in the image"; strings -n 6 vmlinux | grep -ic cachy; strings -n 6 vmlinux | grep -i cachy | sort | uniq -c | sort -rn | head -15
stamp done
EOP
docker run --rm --privileged -v "$REPO":/repo -v /mnt/work:/work -v /tmp/kb.sh:/kb.sh archlinux:latest bash /kb.sh 2>&1 | grep -a -v -E "^\+ " | tail -n 400 | cut -c1-300
ls -la /mnt/work/vmlinuz-elto
