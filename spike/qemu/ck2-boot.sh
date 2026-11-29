#!/bin/bash
# Throwaway CI VM: Arch cloud image, password login for a throwaway user, no keys, no network exposure beyond the runner.
set -x
REPO=$PWD; cd /tmp
curl -sSL -o arch.qcow2 https://geo.mirror.pkgbuild.com/images/latest/Arch-Linux-x86_64-cloudimg.qcow2; ls -la arch.qcow2
qemu-img resize arch.qcow2 12G
cat > user-data <<'UD'
#cloud-config
ssh_pwauth: true
chpasswd:
  expire: false
  users:
    - {name: dev, password: devpass, type: text}
users:
  - {name: dev, sudo: "ALL=(ALL) NOPASSWD:ALL", shell: /bin/bash, lock_passwd: false}
UD
echo "instance-id: spike1" > meta-data
cloud-localds seed.img user-data meta-data
truncate -s 256M /tmp/usb.img; mkfs.ext4 -q -L Backup /tmp/usb.img; ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm
echo "ACCEL=$ACCEL"
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu max \
  -drive file=arch.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw \
  -device qemu-xhci -drive file=/tmp/usb.img,if=none,id=usb0,format=raw -device usb-storage,drive=usb0 -device virtio-vga -display none -serial file:/tmp/serial.log \
  -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=n0 \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
START=$(date +%s)
for i in $(seq 1 90); do
  if sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -p 2222 dev@127.0.0.1 'echo SSH-UP; uname -r' 2>/dev/null; then echo "booted in $(( $(date +%s) - START )) s with $ACCEL"; break; fi
  sleep 8
done
tail -20 /tmp/serial.log
S="sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222 dev@127.0.0.1"
$S 'cat /etc/os-release | head -2; ls /dev/dri; df -h / | tail -1' 
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
echo "== ck2: repackage linux-cachyos as linux-elto (no rebuild)"
$S 'sudo pacman -Sy --noconfirm --needed base-devel licenses >/dev/null 2>&1; findmnt -no SOURCE,FSTYPE,UUID /; findmnt -no SOURCE,FSTYPE,UUID /boot; lsblk -f | head; ls /boot; df -h / | tail -1'
cat > /tmp/ck2.sh <<'EOS'
set -ex
mkdir -p ~/ck && cd ~/ck
B=https://mirror.cachyos.org/repo/x86_64/cachyos
P=$(curl -sS $B/ | grep -oE 'href="linux-cachyos-[0-9][^"]*-x86_64\.pkg\.tar\.zst"' | sed 's/href="//;s/"//' | sort -V | tail -1); echo PKG=$P
curl -sS -O $B/$P; curl -sS -O $B/$P.sig
export GNUPGHOME=$(mktemp -d); chmod 700 $GNUPGHOME
gpg --keyserver hkps://keyserver.ubuntu.com --recv-keys F3B607488DB35A47
gpg --fingerprint F3B607488DB35A47 | sed -n 2p
gpg --verify $P.sig $P 2>&1 | tee verify.txt; grep -q 'Good signature' verify.txt && grep -q '882D CFE4 8E20 51D4 8E25  62AB F3B6 0748 8DB3 5A47' verify.txt
SHA=$(sha256sum $P | cut -d' ' -f1); VER=$(echo $P | sed 's/linux-cachyos-//;s/-x86_64.*//'); echo $VER $SHA
rm -rf src; mkdir src; bsdtar -xf $P -C src; KV=$(ls src/usr/lib/modules)
cat > PKGBUILD <<PB
pkgname=linux-elto
pkgver=${VER%-*}
pkgrel=${VER##*-}
pkgdesc='ElTo kernel: unmodified CachyOS linux-cachyos ${VER} (x86-64 v1), repackaged, not rebuilt'
arch=(x86_64)
url='https://github.com/mo12st/ElTo-Session-open'
license=('GPL-2.0-only')
depends=(coreutils kmod initramfs)
optdepends=('linux-firmware: firmware images needed for some devices')
options=(!strip !debug)
package() {
  cp -a "$HOME/ck/src/usr" "\$pkgdir/usr"
  echo linux-elto > "\$pkgdir/usr/lib/modules/$KV/pkgbase"
  install -Dm644 "\$pkgdir/usr/lib/modules/$KV/vmlinuz" "\$pkgdir/boot/vmlinuz-linux-elto"
  install -Dm644 /dev/stdin "\$pkgdir/etc/mkinitcpio.d/linux-elto.preset" <<'PRE'
ALL_config="/etc/mkinitcpio.conf"
ALL_kver="/boot/vmlinuz-linux-elto"
PRESETS=('default')
default_image="/boot/initramfs-linux-elto.img"
PRE
  install -Dm644 /usr/share/licenses/spdx/GPL-2.0-only.txt "\$pkgdir/usr/share/licenses/linux-elto/GPL-2.0-only.txt" 2>/dev/null || install -Dm644 /usr/share/licenses/common/GPL2/license.txt "\$pkgdir/usr/share/licenses/linux-elto/GPL-2.0-only.txt"
  install -Dm644 /dev/stdin "\$pkgdir/usr/share/licenses/linux-elto/NOTICE" <<'NT'
linux-elto is the unmodified Linux kernel package linux-cachyos ${VER} built by CachyOS
(https://github.com/CachyOS/linux-cachyos), repackaged without recompiling. Only the
package name, the file names under /boot, the mkinitcpio preset and this notice were
added or changed. The kernel version string stays ${KV}.

Linux is licensed under the GNU General Public License, version 2 only (GPL-2.0-only).
The license text is in GPL-2.0-only.txt next to this file.

Corresponding source: the Linux kernel source (https://www.kernel.org) plus the patches
and build files at https://github.com/CachyOS/linux-cachyos and
https://github.com/CachyOS/kernel-patches. On request the ElTo project will also provide
this source for three years from the date it distributed this package.

Original package: linux-cachyos-${VER}-x86_64.pkg.tar.zst
sha256 ${SHA}
signed by CachyOS, key 882D CFE4 8E20 51D4 8E25 62AB F3B6 0748 8DB3 5A47.
NT
}
PB
makepkg -f --nodeps --skipinteg 2>&1 | tail -5
ls -la *.pkg.tar.zst
pacman -Qip linux-elto-*.pkg.tar.zst | head -12
bsdtar -tf linux-elto-*.pkg.tar.zst | grep -E 'boot/|preset|licenses|pkgbase|vmlinuz'
sudo pacman -U --noconfirm linux-elto-*.pkg.tar.zst 2>&1 | tail -6
ls -la /boot; cat /usr/lib/modules/*cachyos/pkgbase
sudo mkinitcpio -p linux-elto 2>&1 | tail -4
ls -la /boot
EOS
$SC /tmp/ck2.sh dev@127.0.0.1:/tmp/
$S 'bash /tmp/ck2.sh 2>&1 | tail -80'
$S 'sudo mkdir -p /tmp/out; sudo cp /boot/vmlinuz-linux-elto /boot/initramfs-linux-elto.img /tmp/out/; sudo chmod -R a+r /tmp/out; findmnt -no SOURCE,FSTYPE,UUID /; cat /proc/cmdline'
$SC "dev@127.0.0.1:/tmp/out/*" /tmp/
ls -la /tmp/vmlinuz-linux-elto /tmp/initramfs-linux-elto.img
ROOT=$($S 'findmnt -no SOURCE /'); CMD=$($S 'cat /proc/cmdline'); echo "ROOT=$ROOT CMD=$CMD"
$S 'sudo poweroff' ; sleep 10
echo "== boot the repackaged kernel on the same disk, -cpu Penryn, then Conroe"
for cpu in Penryn Conroe; do
 timeout 600 qemu-system-x86_64 -accel tcg -cpu $cpu -m 2048 -smp 2 -kernel /tmp/vmlinuz-linux-elto -initrd /tmp/initramfs-linux-elto.img -append "root=$ROOT rw console=ttyS0 loglevel=4" -snapshot -drive file=/tmp/arch.qcow2,if=virtio -display none -serial file:/tmp/boot-$cpu.log -no-reboot -daemonize
 for i in $(seq 1 70); do sleep 6; grep -aqE "login:|Kernel panic" /tmp/boot-$cpu.log && break; done
 echo "--- $cpu"; grep -aE "Linux version|Kernel panic|Mounted|Reached target|login:|Started|systemd\[1\]: (Detected|Hostname)|Freeing|failed|Failed" /tmp/boot-$cpu.log | head -20; tail -3 /tmp/boot-$cpu.log
 pkill -f "qemu-system-x86_64.*boot-$cpu" || pkill qemu-system-x86_64; sleep 2
done
