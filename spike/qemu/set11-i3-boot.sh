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
S="sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222 dev@127.0.0.1"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
qmp() { python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
for a in sys.argv[1:]:
    f.write(a+"\n");f.flush();print(f.readline().strip())
PY
}
sm() { rm -f /tmp/s.ppm; qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"/tmp/s.ppm\"}}" >/dev/null; convert /tmp/s.ppm -resize 1280x800 /tmp/$1.png; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; }
# ---- set11: ElTo i3 session (X11 + zenith-shell pinned, unmodified) on stock Arch, SDDM autologin into elto-i3
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/
$S 'sudo pacman -Syu --noconfirm --needed sddm foot qt6-wayland ttf-ibm-plex ttf-dejavu xorg-server xterm xorg-xhost xorg-xwininfo 2>&1 | tail -2
mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo
sudo bash /tmp/repo/session/elto-i3/install-i3.sh
echo "== install zenith"; sudo bash /tmp/repo/session/elto-i3/install-zenith.sh 2>&1 | tail -25
echo "== pip check"; /opt/zenith-shell/venv/bin/python -c "import fabric; print(\"fabric ok\")" 2>&1 | tail -3
git -C /opt/zenith-shell rev-parse HEAD; ls /opt/zenith-shell | head -30; sudo -u dev true
sudo mkdir -p /etc/sddm.conf.d; printf "[Autologin]\nUser=dev\nSession=elto-i3\n" | sudo tee /etc/sddm.conf.d/z-i3.conf
sudo systemctl disable --now getty@tty1 2>&1 | tail -1
sudo systemctl enable sddm 2>&1 | tail -1
sudo systemctl start sddm; sleep 40'
sm s11_i3_boot
$S 'pgrep -a "i3|picom|python|Xorg" | cut -c1-140; echo --- session log; cat ~/.local/state/elto-i3-session.log | tail -10; echo --- zenith log; tail -30 ~/.local/state/zenith.log; loginctl list-sessions --no-legend; for s in $(loginctl list-sessions --no-legend | cut -d" " -f1); do loginctl show-session $s -p Type -p Desktop -p State; done'
sleep 20; sm s11_i3_later
U='sudo -u dev DISPLAY=:0 XAUTHORITY=/home/dev/.Xauthority XDG_RUNTIME_DIR=/run/user/1000'
$S 'A=$(ps -C Xorg -o args= | sed -n "s/.*-auth \([^ ]*\).*/\1/p"); echo AUTH=$A; sudo DISPLAY=:0 XAUTHORITY=$A xhost +local: '
$S "$U sh -c 'nohup xterm >/tmp/xterm.err 2>&1 </dev/null &'"; sleep 4
$S "$U sh -c 'cat /tmp/xterm.err | head; pgrep -a xterm; i3-msg -t get_tree | head -c 1500; echo; i3-msg -t get_workspaces; xwininfo -root -tree | head -20; i3 --version'" 2>&1 | cut -c1-400
sm s11_i3_foot
$S "$U sh -c 'nohup quickshell -p /opt/elto-session/elto-files/trail.qml >/tmp/trail.log 2>&1 </dev/null &'" ; sleep 4
$S 'echo trail log; head -5 /tmp/trail.log; true'
echo "== black screen check: stop picom"
$S 'pkill -x picom; sleep 3; pgrep -a "i3|picom|zenith|python" | cut -c1-120; tail -5 ~/.local/state/zenith.log | cut -c1-200'
sm s11_i3_nopicom
$S "$U sh -c 'xsetroot -solid red; nohup xterm -e top >/dev/null 2>&1 </dev/null &'"; sleep 4; sm s11_i3_red
