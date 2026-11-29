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
for V in A B; do
  cp ../cfg .config
  F="/repo/elto-kernel/config-elto.fragment /repo/elto-kernel/config-elto-trim.fragment"
  [ $V = B ] && F="$F /repo/elto-kernel/config-elto-pre2007.fragment"
  ./scripts/kconfig/merge_config.sh -m .config $F >/dev/null 2>&1; make olddefconfig >/dev/null 2>&1
  make prepare >/dev/null 2>&1
  make -n -j1 vmlinux modules 2>/dev/null | grep -o -E ' -c -o [^ ]+\.o ' | awk '{print $3}' | sort -u > /work/objs.$V
  echo "variant $V unique objects: $(wc -l < /work/objs.$V)   =m: $(grep -c '=m' .config)  =y: $(grep -c '=y' .config)"
  cp .config /work/config.$V
done
echo "== removed objects by dir (A minus B)"
comm -23 /work/objs.A /work/objs.B | awk -F/ '{print $1"/"$2"/"$3}' | sort | uniq -c | sort -rn | head -40
echo "== still enabled check (B): "
grep -E "^CONFIG_(FORCEDETH|SKY2|VIA_RHINE|SIS900|R8169|ATH5K|ATH9K|B43|IWL3945|ATA_PIIX|PATA_AMD|PATA_VIA|PATA_JMICRON|SATA_AHCI|SND_HDA_INTEL|SND_INTEL8X0|YENTA|PCCARD|PARPORT|FIREWIRE|DRM_RADEON|DRM_NOUVEAU|DRM_I915|FB_VESA|USB_UHCI_HCD|USB_OHCI_HCD|MOUSE_PS2|X86_64_VERSION)=" /work/config.B | tr '\n' ' '
EOP
docker run --rm --privileged -v "$REPO/pr":/repo -v /mnt/work:/work -v /tmp/kp.sh:/kp.sh archlinux:latest bash /kp.sh 2>&1 | tail -n 80 | cut -c1-900
