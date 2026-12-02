#!/bin/bash
# set29: session-from-package VM test. Install the pkg-ci-built packages (elto-testing-packages
# artifact) on a clean Arch cloud VM with sddm, log into the ElTo session, screenshot, then
# pacman -R everything and screenshot the greeter again. No repo installer involved.
set -x
RUN_ID=${SET29_RUN_ID:-46944764092}   # pkg-ci run of record for the packages under test (deps1: includes elto-settings)
cd /tmp
echo "== download artifact from run $RUN_ID"
rm -rf /tmp/pkgs && mkdir -p /tmp/pkgs
gh run download "$RUN_ID" -R mo12st/ElTo-Session-open -n elto-testing-packages -D /tmp/pkgs
find /tmp/pkgs -name "*.pkg.tar.zst" | sort
ls -la /tmp/pkgs/new/ 2>/dev/null || ls -la /tmp/pkgs/
[ -n "$(find /tmp/pkgs -name '*.pkg.tar.zst' | head -1)" ] || { echo "FAIL: artifact download gave no packages"; exit 1; }

curl -sSL -o arch.qcow2 https://geo.mirror.pkgbuild.com/images/latest/Arch-Linux-x86_64-cloudimg.qcow2; ls -la arch.qcow2
qemu-img resize arch.qcow2 14G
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
echo "instance-id: spike29" > meta-data
cloud-localds seed.img user-data meta-data
ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm
echo "ACCEL=$ACCEL"
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu max \
  -drive file=arch.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw \
  -device virtio-vga -device qemu-xhci -device usb-tablet -display none -serial file:/tmp/serial.log \
  -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=n0 \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
START=$(date +%s)
for i in $(seq 1 90); do
  if sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -p 2222 dev@127.0.0.1 'echo SSH-UP' 2>/dev/null; then echo "booted in $(( $(date +%s) - START )) s with $ACCEL"; break; fi
  sleep 8
done
S="timeout 200 sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222 dev@127.0.0.1"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
$S 'uname -r; cat /etc/os-release | head -2'

qmp() { python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
for a in sys.argv[1:]:
    f.write(a+"\n");f.flush();print(f.readline().strip())
PY
}
sm() { rm -f /tmp/s.ppm; qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"/tmp/s.ppm\"}}" >/dev/null; convert /tmp/s.ppm -resize 1280x800 /tmp/$1.png; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; echo "===== END-SHOT $1 ====="; }
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }

echo "== copy packages and install with pacman -U (deps from Arch repos)"
PKGS=(/tmp/pkgs/new/*.pkg.tar.zst); [ -e "${PKGS[0]}" ] || PKGS=(/tmp/pkgs/*.pkg.tar.zst)
$SC "${PKGS[@]}" dev@127.0.0.1:/tmp/ 2>&1 | tail -2
$S 'sudo pacman -Sy --noconfirm 2>&1 | tail -1
sudo pacman -U --noconfirm /tmp/elto-*-1-*.pkg.tar.zst 2>&1 | tail -4
echo "--- installed:"; pacman -Q elto elto-session elto-settings elto-plymouth
echo "--- session entry:"; ls -la /usr/share/wayland-sessions/ 2>&1
echo "--- sddm conf:"; cat /etc/sddm.conf.d/elto.conf 2>&1
echo "--- key files:"; ls -la /usr/bin/elto-session /opt/elto-session 2>&1 | head -5'
$S 'pacman -Q elto-session elto-settings >/dev/null' || { echo "FAIL: packages did not install"; exit 1; }
sm s29_1_installed_boot

echo "== start sddm (elto session is the only wayland entry)"
$S 'sudo pacman -S --noconfirm --needed sddm 2>&1 | tail -1
sudo rm -f /usr/share/wayland-sessions/plasma*.desktop /usr/share/xsessions/plasma*.desktop
sudo systemctl disable --now getty@tty1 2>&1 | tail -1
sudo systemctl enable sddm 2>&1 | tail -1
sudo systemctl start sddm; sleep 30; systemctl is-active sddm'
sm s29_2_greeter

echo "== log in (dev/devpass)"
$S "mkdir -p ~/.config; printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > ~/.config/kscreenlockerrc"
for k in d e v p a s s ret; do key $k; done; sleep 35
sm s29_3_session
$S 'for s in $(loginctl list-sessions --no-legend | cut -d" " -f1); do loginctl show-session $s -p Name -p Type -p Class -p Desktop; done; echo --- procs; pgrep -a "kwin|quickshell|elto" | cut -c1-110 | head -12; echo --- log; tail -8 ~/.local/state/elto-session.log 2>&1'

echo "== remove the packages, restart sddm"
$S 'sudo systemctl stop sddm; sleep 3
sudo pacman -R --noconfirm elto elto-plymouth elto-settings elto-session 2>&1 | tail -3
echo "--- after removal:"; ls /usr/share/wayland-sessions/ 2>&1; ls /opt/elto-session 2>&1 | head -2; ls /etc/sddm.conf.d/ 2>&1; pacman -Q elto elto-session elto-settings elto-plymouth 2>&1
sudo systemctl start sddm; sleep 25; systemctl is-active sddm'
sm s29_4_greeter_after_removal
echo "== set29 done"
