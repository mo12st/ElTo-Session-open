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

shot() { rm -f "$1"; python3 - "$1" <<'PY'
import socket,json,sys,time
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"screendump","arguments":{"filename":sys.argv[1]}})+"\n");f.flush();print(f.readline().strip())
PY
convert "$1" /tmp/$2.png 2>&1; ls -la /tmp/$2.png; echo "===== BEGIN-SHOT $2 ====="; base64 -w0 /tmp/$2.png; echo; }
shot /tmp/vm1.ppm vm1
qmp() { python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
for a in sys.argv[1:]:
    f.write(a+"\n");f.flush();print(f.readline().strip())
PY
}
echo "== provision full session"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/ 2>&1 | tail -2
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python plymouth >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
sudo pacman -S --noconfirm --needed plasma5support 2>&1 | tail -4; pacman -Q plasma5support
mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo && sudo bash /tmp/repo/session/install.sh 2>&1 | tail -5
ls -la /usr/local/bin/elto-session /usr/local/bin/elto-windowlist /usr/share/wayland-sessions/elto.desktop /etc/xdg/kdeglobals /etc/xdg/kwinrc
sudo systemctl disable --now getty@tty1 2>&1 | tail -1
sudo systemctl enable sddm 2>&1 | tail -1
'

SSHW() { for n in $(seq 1 60); do $S 'echo up' 2>/dev/null && return 0; sleep 5; done; return 1; }
echo "== A: install results"
$S 'pacman -Q plymouth; grep -E "^HOOKS|^MODULES" /etc/mkinitcpio.conf; grep CMDLINE_LINUX_DEFAULT /etc/default/grub; plymouth-set-default-theme; ls /usr/share/plymouth/themes/elto | head -3; ls /usr/share/plymouth/themes/elto | wc -l; ls /etc/mkinitcpio.conf.elto-bak /etc/default/grub.elto-bak; sudo lsinitcpio /boot/initramfs-linux.img | grep -ci plymouth; sudo lsinitcpio /boot/initramfs-linux.img | grep "themes/elto" | head -3; sudo grep -c "quiet splash" /boot/grub/grub.cfg; sudo md5sum /etc/mkinitcpio.conf /etc/default/grub'
echo "== A2: idempotent rerun"
$S 'sudo bash /tmp/repo/session/install.sh 2>&1 | tail -3; grep -E "^HOOKS" /etc/mkinitcpio.conf; grep CMDLINE_LINUX_DEFAULT /etc/default/grub; sudo md5sum /etc/mkinitcpio.conf /etc/default/grub'
shot_boot() { shot /tmp/b_$1.ppm $1 >/dev/null 2>&1; echo "bshot $1"; }
bootcap() { # name
  $S 'sudo systemd-run --no-block bash -c "sleep 2; reboot"' ; sleep 4
  for n in $(seq 1 16); do shot /tmp/b.ppm $1_$n; sleep 3; done
  SSHW; $S 'systemctl is-system-running; cat /proc/cmdline; sudo journalctl -b -u plymouth-start --no-pager 2>&1 | tail -4; sudo lsinitcpio /boot/initramfs-linux.img | grep -ci plymouth; ls /run/plymouth 2>&1 | head -2'
}
echo "== B: normal boot with splash"; bootcap normal
echo "== C: one-time bypass (params added to grub.cfg linux lines)"
$S 'sudo sed -i -E "s|^(\s*linux\s.*)$|\1 plymouth.enable=0 disablehooks=plymouth|" /boot/grub/grub.cfg; sudo grep -c "plymouth.enable=0" /boot/grub/grub.cfg'
bootcap bypass
echo "== D: permanent rollback"
$S 'sudo bash /usr/share/plymouth/themes/elto/rollback.sh 2>&1 | tail -4; grep -E "^HOOKS" /etc/mkinitcpio.conf; grep CMDLINE_LINUX_DEFAULT /etc/default/grub; plymouth-set-default-theme; sudo lsinitcpio /boot/initramfs-linux.img | grep -ci plymouth; sudo grep -c "quiet splash" /boot/grub/grub.cfg'
bootcap rolledback
