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
echo "== provision: fresh Arch VM, NO install.sh; build + install the package"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/ 2>&1 | tail -2
$S 'mkdir -p ~/repo && tar -xzf /tmp/repo.tgz -C ~/repo; cd ~/repo/packaging/arch; sudo pacman -Syu --noconfirm --needed base-devel git >/tmp/pm0.log 2>&1; tail -1 /tmp/pm0.log
sudo pacman -S --noconfirm --needed $(sed "s/#.*$//" ../../elto-packages/lists/90-build.packages | tr -s " \t" "\n" | grep -v "^$" | sort -u) 2>&1 | tail -2
echo "== makepkg"; bash build-repo.sh 2>&1 | tail -25
echo "== package contents"; for p in repo/elto-session-*.pkg.tar.zst repo/elto-2*.pkg.tar.zst; do echo $p; pacman -Qip $p | grep -E "^(Name|Version|Depends On)" | cut -c1-300; done
pacman -Qlp repo/elto-session-*.pkg.tar.zst | grep -E "usr/bin|wayland-sessions|os-release|hostname|etc/issue|usr/local" | head
echo "== os-release before"; head -2 /etc/os-release
echo "== pacman -U"; sudo pacman -U --noconfirm repo/elto-session-*.pkg.tar.zst repo/elto-2*.pkg.tar.zst 2>&1 | tail -25
echo "== os-release after"; head -2 /etc/os-release; pacman -Q elto elto-session; pacman -Qk elto-session | tail -2; ls /usr/share/wayland-sessions; ls -l /usr/lib/polkit-1/polkit-agent-helper-1
sudo systemctl disable --now getty@tty1 2>&1 | tail -1; sudo systemctl enable sddm 2>&1 | tail -1; sudo systemctl start sddm; sleep 30; systemctl is-active sddm'
shot /tmp/vm1.ppm pkgA_greeter
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }
$S "mkdir -p ~/.config/elto; echo {} > ~/.config/elto/theme.json"
for k in d e v p a s s ret; do key $k; done
for i in $(seq 1 40); do $S 'pgrep -u dev quickshell >/dev/null' && break; sleep 5; done; sleep 25
shot /tmp/vm2.ppm pkgB_session
$S 'pgrep -u dev -a "kwin|quickshell" | cut -c1-130; loginctl list-sessions --no-legend; echo --- log; tail -12 ~/.local/state/elto-session.log'
$S 'pkill -f welcome.qml'; sleep 3
shot /tmp/vm3.ppm pkgC_session_after_welcome
