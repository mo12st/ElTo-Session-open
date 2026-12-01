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
ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm
echo "ACCEL=$ACCEL"
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu max \
  -drive file=arch.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw \
  -device virtio-vga -display none -serial file:/tmp/serial.log \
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
# Which Arch package ships each KDE settings module, and what each costs. Package metadata only (L1: says nothing about running).
MODS="kcm_kscreen kcm_pulseaudio kcm_notifications kcm_powerdevilprofilesconfig kcm_powerdevilactivitiesconfig kcm_powerdevilglobalconfig kcm_kwin_virtualdesktops kcm_kwinoptions kcm_kwin_effects kcm_kwintabbox kcm_kwinscreenedges kcm_kwinrules kcm_kwin_scripts kcm_bluetooth kcm_printer_manager kcm_mouse kcm_touchpad kcm_networkmanagement kcm_proxy kcm_colors kcm_cursortheme kcm_lookandfeel kcm_fonts kcm_regionandlang kcm_keyboard kcm_users kcm_componentchooser kcm_autostart kcm_nighttime kcm_nightcolor kcm_access kcm_workspace kcm_desktoptheme kcm_icons kcm_style kcm_splashscreen kcm_sddm kcm_wallpaper kcm_screenlocker kcm_feedback kcm_about-distro kcm_energyinfo kcm_updates kcm_clipboard kcm_notifications kcm_soundtheme kcm_mobile_power kcm_kded kcm_baloofile kcm_gamecontroller kcm_tablet kcm_touchscreen kcm_keys kcm_smserver kcm_recentFiles kcm_desktoppaths kcm_trash kcm_webshortcuts kcm_nightcolor"
$S 'sudo pacman -Sy --noconfirm >/dev/null 2>&1; sudo pacman -Fy 2>&1 | tail -1'
for m in $MODS; do echo "MOD $m $($S "pacman -F $m.desktop 2>/dev/null | head -2 | tr '\n' ' '" | cut -c1-160)"; done
for p in systemsettings plasma-workspace plasma-desktop kscreen powerdevil bluedevil plasma-nm plasma-pa print-manager kinfocenter kwallet-pam spectacle kdeplasma-addons plasma-systemmonitor kde-cli-tools kactivitymanagerd libkscreen kwin plasma-integration; do echo "PKG $p $($S "pacman -Si $p 2>/dev/null | grep -E '^(Download Size|Installed Size)' | tr '\n' ' '")"; done
echo "PKGDEPS"; for p in systemsettings plasma-desktop; do $S "pacman -Si $p | grep -E '^(Name|Depends On)'" | cut -c1-600; done
