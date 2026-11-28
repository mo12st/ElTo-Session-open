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

shot() { rm -f "$1"; python3 - "$1" <<'PY'
import socket,json,sys,time
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"screendump","arguments":{"filename":sys.argv[1]}})+"\n");f.flush();print(f.readline().strip())
PY
convert /tmp/$2.ppm /tmp/$2.png 2>&1; ls -la /tmp/$2.png; echo "===== BEGIN-SHOT $2 ====="; base64 -w0 /tmp/$2.png; echo; }
shot /tmp/vm1.ppm vm1
echo "== corners per world"
tar -C $REPO/pr --exclude=.git --exclude=spike -czf /tmp/repo.tgz . 
$SC /tmp/repo.tgz dev@127.0.0.1:/tmp/
$S 'mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo; sudo pacman -S --noconfirm --needed kconfig python 2>&1 | tail -1; which kwriteconfig6'
ENVV='XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus WAYLAND_DISPLAY=wayland-0 QT_QPA_PLATFORM=wayland XDG_SESSION_TYPE=wayland'
for w in classic flow y2k mono; do
  echo "== world $w"
  $S "export $ENVV; python3 /tmp/repo/elto-worlds/elto-world apply /tmp/repo/elto-worlds/worlds/$w 2>&1 | python3 -c 'import sys,json; d=json.load(sys.stdin); print([ (x[\"step\"],x[\"status\"]) for x in d.get(\"steps\",[])][:12], d.get(\"ok\"))' 2>&1 | head -3; grep -a -A2 org.kde.kdecoration2 ~/.config/kwinrc; grep -a -o 'r\"*[^ ]*' /dev/null"
  $S "export $ENVV; pkill foot; pkill kcalc; dbus-send --session --dest=org.kde.KWin --type=method_call /KWin org.kde.KWin.reconfigure; sleep 3; setsid foot -e sh -c 'echo $w; sleep 3000' >/dev/null 2>&1 < /dev/null & sleep 2; XDG_CURRENT_DESKTOP=KDE QT_QPA_PLATFORMTHEME=kde setsid kcalc >/tmp/kc.log 2>&1 < /dev/null & sleep 5"
  shot /tmp/x_$w.ppm x_$w
  $S 'ls ~/.local/share/aurorae/themes/; grep -a -c "A" ~/.local/share/aurorae/themes/*/decoration.svg | head'
done
