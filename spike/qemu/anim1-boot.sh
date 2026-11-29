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
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python ffmpeg qt6-multimedia qt6-imageformats >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
sudo pacman -S --noconfirm --needed plasma5support 2>&1 | tail -4; pacman -Q plasma5support
mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo && sudo bash /tmp/repo/session/install.sh 2>&1 | tail -5
ls -la /usr/local/bin/elto-session /usr/local/bin/elto-windowlist /usr/share/wayland-sessions/elto.desktop /etc/xdg/kdeglobals /etc/xdg/kwinrc
sudo systemctl disable --now getty@tty1 2>&1 | tail -1
sudo systemctl enable sddm 2>&1 | tail -1
sudo systemctl start sddm; sleep 30
systemctl is-active sddm; cat /etc/sddm.conf.d/elto.conf'
shot /tmp/vm1.ppm full1_greeter
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }
$S "mkdir -p ~/.config/elto; echo {} > ~/.config/elto/theme.json"
echo "== wrong password"
for k in x x x ret; do key $k; done; sleep 3
shot /tmp/vm2.ppm full2_wrong
echo "== right password"
$S 'sudo faillock --user dev --reset; sudo faillock --user dev | tail -2'
for k in backspace backspace backspace backspace backspace backspace backspace backspace; do key $k; done
for k in d e v p a s s ret; do key $k; done
sleep 20
$S 'for s in $(loginctl list-sessions --no-legend | cut -d" " -f1); do loginctl show-session $s -p Name -p Type -p Class -p State -p Desktop; done; pgrep -a "kwin|quickshell|elto|foot" | cut -c1-110; echo --- log; tail -15 ~/.local/state/elto-session.log 2>&1; sudo cat /home/dev/.local/state/elto-session.log 2>&1 | tail -12'
shot /tmp/vm3.ppm full3_session
U='sudo -u dev WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus'
click() { # x y in 1280x800
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"abs","data":{"axis":"x","value":'$(($1*32767/1280))'}},{"type":"abs","data":{"axis":"y","value":'$(($2*32767/800))'}}]}}' >/dev/null
sleep 1
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":true,"button":"left"}}]}}' >/dev/null
sleep 0.3
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":false,"button":"left"}}]}}' >/dev/null
sleep 3; }
lockit() { $S "$U busctl --user call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver Lock 2>&1; sleep 8"; }

move() { qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"abs","data":{"axis":"x","value":'$(($1*32767/1280))'}},{"type":"abs","data":{"axis":"y","value":'$(($2*32767/800))'}}]}}' >/dev/null; sleep 1.5; }
rclick() { move $1 $2
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":true,"button":"right"}}]}}' >/dev/null; sleep 0.3
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":false,"button":"right"}}]}}' >/dev/null; sleep 2; }

ENVU='sudo -u dev env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde XDG_CURRENT_DESKTOP=KDE HOME=/home/dev'

LOGC='sudo cat /home/dev/.local/state/elto-session.log 2>/dev/null'
ENVU='sudo -u dev env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus'
cat > /tmp/setwp.py <<'PY'
import json,sys,os
p=os.path.expanduser('~/.config/elto/theme.json')
json.dump({'options':{'wallpaper':sys.argv[1]}},open(p,'w'))
PY
sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222 /tmp/setwp.py dev@127.0.0.1:/tmp/setwp.py
setwp() { $S "python3 /tmp/setwp.py $1"; sleep 8; }
echo "== W0 make media"
$S 'pkill -f [w]elcome.qml; mkdir -p ~/.config/elto/wallpapers; cd ~/.config/elto/wallpapers
ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=480x270:rate=10 -t 4 loop.gif
ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=1280x720:rate=15 -t 4 -c:v libwebp_anim -loop 0 -quality 40 loop.webp
ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=1280x720:rate=30 -t 10 -c:v libx264 -pix_fmt yuv420p -preset veryfast loop.mp4
ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=640x360:rate=30 -t 5 -c:v libvpx-vp9 -b:v 500k -deadline realtime loop.webm
ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=320x180:rate=10 -t 2 -f apng loop.apng
ls -la; nproc; free -m | head -2; pacman -Q qt6-multimedia qt6-imageformats ffmpeg'
echo "== W1 gif"; setwp loop.gif; shot /tmp/a1.ppm an_gif1; sleep 2; shot /tmp/a2.ppm an_gif2
$S "$LOGC | grep -a ELTOWALL | tail -3"
echo "== W2 webp"; setwp loop.webp; shot /tmp/a3.ppm an_webp1; sleep 2; shot /tmp/a4.ppm an_webp2
$S "$LOGC | grep -a ELTOWALL | tail -3"
echo "== W3 mp4"; setwp loop.mp4; shot /tmp/a5.ppm an_mp4a; sleep 3; shot /tmp/a6.ppm an_mp4b
$S "$LOGC | grep -a ELTOWALL | tail -4"
echo "== W4 webm"; setwp loop.webm; shot /tmp/a7.ppm an_webm
$S "$LOGC | grep -a ELTOWALL | tail -3"
echo "== W5 apng"; setwp loop.apng; shot /tmp/a8.ppm an_apng
$S "$LOGC | grep -a 'ELTOWALL\|rror' | tail -4 | cut -c1-200"
echo "== W6 CPU webp (60s) then mp4 (120s)"
setwp loop.webp
$S 'top -b -n 7 -d 10 -w 160 | grep -E "^%Cpu|quickshell|kwin_wayland" | tail -21'
setwp loop.mp4
$S 'top -b -n 13 -d 10 -w 160 | grep -E "^%Cpu|quickshell|kwin_wayland" | tail -39'
echo "== W7 baseline static CPU (30s)"
setwp ""
$S 'top -b -n 4 -d 10 -w 160 | grep -E "^%Cpu|quickshell|kwin_wayland" | tail -12'
echo "== W8 fullscreen pause"
setwp loop.mp4
shot /tmp/b1.ppm an_fs_before
$S "$ENVU setsid foot -F -T FS >/tmp/foot.log 2>&1 < /dev/null & sleep 6; echo fs"
shot /tmp/b2.ppm an_fs_during
$S "$LOGC | grep -a ELTOWALL | tail -3; top -b -n 3 -d 5 -w 160 | grep -E 'quickshell' | tail -3"
$S 'pkill foot; sleep 4; true'
shot /tmp/b3.ppm an_fs_after
$S "$LOGC | grep -a ELTOWALL | tail -3"
echo "== W9 fallback: remove qt6-multimedia"
$S 'sudo pacman -Rdd --noconfirm qt6-multimedia 2>&1 | tail -1; pacman -Q qt6-multimedia 2>&1'
setwp loop.webm
$S 'sudo systemd-run --no-block bash -c "loginctl terminate-user dev; sleep 3; systemctl restart sddm"'; sleep 40
for k in d e v p a s s ret; do key $k; done; for n in $(seq 1 40); do $S 'pgrep -u dev quickshell >/dev/null' && break; sleep 5; done; sleep 10
shot /tmp/c1.ppm an_fallback
$S "$LOGC | grep -a 'ELTOWALL' | tail -4 | cut -c1-200; pgrep -a quickshell | cut -c1-80"
