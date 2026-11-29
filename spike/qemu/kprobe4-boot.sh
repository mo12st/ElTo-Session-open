#!/bin/bash
# Object-count probe: legacy-safe trim (A) vs plus pre-2007 removal (B). No compile.
set -x
REPO=$PWD
sudo mkdir -p /mnt/work && sudo chmod 777 /mnt/work
cat > /tmp/kp.sh <<'EOP'
pacman -Syu --noconfirm base-devel git bc cpio gettext libelf pahole perl python tar xz flex bison wget >/tmp/pac.log 2>&1
cd /work; wget -q https://github.com/CachyOS/linux/releases/download/cachyos-7.3.6-3/cachyos-7.3.6-3.tar.gz && tar xf cachyos-7.3.6-3.tar.gz
wget -q -O cfg https://raw.githubusercontent.com/CachyOS/linux-cachyos/25259ced6c7c8c68796d2a47d98cafb96ccdd603/linux-cachyos/config
cd cachyos-7.3.6-3
for V in C; do
  cp ../cfg .config
  make olddefconfig >/dev/null 2>&1
  make prepare >/dev/null 2>&1
  make -n -j1 vmlinux modules 2>/dev/null | grep -o -E ' -c -o [^ ]+\.o ' | awk '{print $3}' | sort -u > /work/objs.$V
  echo "variant $V (pure CachyOS config, no trim, no fragments) unique objects: $(wc -l < /work/objs.$V)   =m: $(grep -c '=m' .config)  =y: $(grep -c '=y' .config)"
  grep -E "^CONFIG_(LTO_CLANG_THIN|LTO_CLANG_FULL|CC_IS_CLANG|DEBUG_INFO_NONE|DEBUG_INFO_BTF)=" .config
done
EOP
docker run --rm --privileged -v "$REPO/pr":/repo -v /mnt/work:/work -v /tmp/kp.sh:/kp.sh archlinux:latest bash /kp.sh 2>&1 | tail -n 80 | cut -c1-900
