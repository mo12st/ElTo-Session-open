#!/bin/bash
# Config + object-count probe for linux-elto trim (no compile). Source tarball + CachyOS config + ElTo fragments.
set -x
REPO=$PWD
sudo mkdir -p /mnt/work && sudo chmod 777 /mnt/work
cat > /tmp/kp.sh <<'EOP'
set -x
pacman -Syu --noconfirm base-devel git bc cpio gettext libelf pahole perl python tar xz flex bison wget >/tmp/pac.log 2>&1; tail -1 /tmp/pac.log
cd /work; wget -q https://github.com/CachyOS/linux/releases/download/cachyos-7.3.6-3/cachyos-7.3.6-3.tar.gz && tar xf cachyos-7.3.6-3.tar.gz; ls
wget -q -O cfg https://raw.githubusercontent.com/CachyOS/linux-cachyos/25259ced6c7c8c68796d2a47d98cafb96ccdd603/linux-cachyos/config
cd cachyos-7.3.6-3
for V in A; do
  cp ../cfg .config
  F="/repo/elto-kernel/config-elto.fragment /repo/elto-kernel/config-elto-trim.fragment"
  if [ $V = B ]; then printf '# CONFIG_DRM_AMDGPU is not set\n' > /tmp/noamd; F="$F /tmp/noamd"; fi
  ./scripts/kconfig/merge_config.sh -m .config $F >/dev/null 2>&1; make olddefconfig >/dev/null 2>&1
  echo "== variant $V"
  grep -E "^CONFIG_(X86_64_VERSION|GENERIC_CPU|DEBUG_INFO_NONE|DEBUG_INFO_BTF|FORCEDETH|SKY2|8139TOO|VIA_RHINE|PCCARD|YENTA|PARPORT|FIREWIRE|ATA_PIIX|SATA_AHCI|PATA_AMD|SATA_NV|DRM_RADEON|DRM_NOUVEAU|DRM_I915|DRM_AMDGPU|ATH5K|ATH9K|B43|IWL3945|SND_HDA_INTEL|USB_UHCI_HCD|USB_EHCI_HCD|USB_OHCI_HCD|INPUT_MOUSE|MOUSE_PS2|KEYBOARD_ATKBD|XEN|HYPERV|MEGARAID_SAS)=" .config | sort | tr '\n' ' '
  echo
  echo "builtin_or_module_y=$(grep -c '=y' .config) m=$(grep -c '=m' .config)"
  make prepare >/dev/null 2>&1
  make -n -j1 vmlinux modules 2>/dev/null | grep -o -E ' -c -o [^ ]+\.o ' | awk '{print $3}' > /work/objs.txt
  n=$(wc -l < /work/objs.txt)
  echo "== depth2"; awk -F/ '{print $1"/"$2}' /work/objs.txt | sort | uniq -c | sort -rn | head -25
  echo "== depth3"; awk -F/ '{print $1"/"$2"/"$3}' /work/objs.txt | sort | uniq -c | sort -rn | head -60
  echo "== depth4 net/media/gpu/staging/sound"; awk -F/ '$1=="drivers"&&($2=="net"||$2=="media"||$2=="staging"||$2=="gpu"||$2=="usb"||$2=="scsi"||$2=="infiniband"||$2=="bluetooth"||$2=="iio"||$2=="platform"){print $1"/"$2"/"$3"/"$4}' /work/objs.txt | sort | uniq -c | sort -rn | head -90
  echo "variant $V compile-commands=$n"
  cp .config /work/config.$V
done
EOP
docker run --rm --privileged -v "$REPO/pr":/repo -v /mnt/work:/work -v /tmp/kp.sh:/kp.sh archlinux:latest bash /kp.sh 2>&1 | tail -n 400 | cut -c1-900
