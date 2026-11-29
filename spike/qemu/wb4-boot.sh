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
$S 'sudo pacman -Syu --noconfirm --needed waybar sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python ffmpeg qt6-multimedia qt6-imageformats >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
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
setwp() { $S "python3 /tmp/setwp.py ${1:-none}"; sleep 8; }

BE="$ENVU /opt/elto-session/taskbar/elto-taskbar-backend"
RTD=/run/user/1000/elto-waybar
mkj() { printf '%s\n' "$2" > /tmp/th_$1.json; $SC /tmp/th_$1.json dev@127.0.0.1:/tmp/th_$1.json; }
mkj default '{}'
mkj top_show '{"options":{"waybarPosition":"top","notchMode":"show"}}'
mkj top_hidden '{"options":{"waybarPosition":"top","notchMode":"hidden"}}'
mkj left '{"options":{"waybarPosition":"left"}}'
mkj right '{"options":{"waybarPosition":"right"}}'
mkj bottom '{"options":{"waybarPosition":"bottom"}}'
mkj dark '{"colors":{"cream":"#1b1f27","creamDark":"#252a34","green":"#e6e9ef","rust":"#7aa2f7","inactiveBg":"#323846"}}'
mkj custom '{"colors":{"cream":"#fafafa","creamDark":"#e8eaf0","green":"#222222","rust":"#3a5ba9"},"options":{"waybarPosition":"top","notchMode":"hidden"}}'
mkj elto '{"options":{"taskbarBackend":"elto"}}'
printf '#!/bin/bash\nsetsid foot -T "$1" sleep 1000 >/dev/null 2>&1 </dev/null &\n' > /tmp/mkwin.sh
printf '#!/bin/bash\nsetsid foot -T "A&B <x> & more" sleep 1000 >/dev/null 2>&1 </dev/null &\n' > /tmp/mkamp.sh
$SC /tmp/mkwin.sh /tmp/mkamp.sh dev@127.0.0.1:/tmp/
th() { $S "cp /tmp/th_$1.json ~/.config/elto/theme.json; $BE elto; sleep 1; $BE waybar; echo exit=\$?; sleep 4; $BE status"; }
mk() { $S "$ENVU bash /tmp/mkwin.sh $1"; sleep 1.2; }
$S 'pkill -f [w]elcome.qml; pkill -f elto-welcome'
echo "== P1 default (option unset)"; sleep 4
$S "$ENVU waybar --version; kwin_wayland --version; $BE status; pgrep -a waybar | cut -c1-100; pgrep -af bridge.py | cut -c1-100; ls -la $RTD; cat $RTD/active; $LOGC | grep -a ELTODOCK | tail -4; tail -5 ~/.local/state/elto-waybar.log; tail -3 ~/.local/state/elto-waybar-bridge.log"
shot /tmp/p1.ppm wb_default
echo "== P2 elto then waybar"
$S "$BE elto; echo exit=\$?; sleep 3; $BE status; pgrep -c waybar; $LOGC | grep -a ELTODOCK | tail -2"
shot /tmp/p2.ppm wb_elto
$S "$BE waybar; echo exit=\$?; sleep 3; $BE status; $LOGC | grep -a ELTODOCK | tail -2"
shot /tmp/p2b.ppm wb_back
echo "== P3 fallback"
$S "pkill -x waybar; sleep 1; pgrep -c waybar; s=\$(date +%s); $ENVU ELTO_WAYBAR_BIN=/bin/false /opt/elto-session/taskbar/elto-taskbar-backend waybar; echo exit=\$? secs=\$((\$(date +%s)-s)); $BE status; $LOGC | grep -a ELTODOCK | tail -2"
shot /tmp/p3.ppm wb_fallback
$S "$BE waybar; echo exit=\$?; sleep 3; $BE status"
echo "== P4 windows, title escaping"
mk w1; mk w2; mk w3
$S "$ENVU bash /tmp/mkamp.sh"; sleep 4
$S "tail -4 ~/.local/state/elto-waybar-bridge.log; grep -ai 'markup\|pango\|error\|critical' ~/.local/state/elto-waybar.log | tail -5; cat $RTD/w*.json"
shot /tmp/p4.ppm wb_windows
echo "== P5 click focus"
$S "$ENVU bash -c 'echo activate x > $RTD/cmd'; sleep 1; tail -2 ~/.local/state/elto-waybar-bridge.log"
echo "== P6 fullscreen"
printf '#!/bin/bash\nfoot -F -T "FS$1" sleep 1000 >/dev/null 2>&1 </dev/null &\necho $! > /tmp/fs$1.pid\nwait\n' > /tmp/fs.sh
printf '#!/bin/bash\nkill $(cat /tmp/fs$1.pid); sleep 1; pkill -f "FS$1"\n' > /tmp/fskill.sh
$SC /tmp/fs.sh /tmp/fskill.sh dev@127.0.0.1:/tmp/
fsup() { $S "$ENVU setsid bash /tmp/fs.sh $1 >/dev/null 2>&1 </dev/null &"; sleep 5; }
fsdown() { $S "bash /tmp/fskill.sh $1; sleep 4; pgrep -af 'foot -F' | cut -c1-80"; }
fsup 1; $S "tail -2 ~/.local/state/elto-waybar-bridge.log"
shot /tmp/p6a.ppm wb_fs_during
fsdown 1; $S "tail -2 ~/.local/state/elto-waybar-bridge.log"
shot /tmp/p6b.ppm wb_fs_after
fsup 2; fsdown 2; fsup 3; fsdown 3
$S "grep -a fullscreen ~/.local/state/elto-waybar-bridge.log"
shot /tmp/p6c.ppm wb_fs_twice
echo "== P7 15 windows"
for n in 4 5 6 7 8 9 10 11 12 13 14 15; do mk w$n; done; sleep 4
$S "grep -a config ~/.local/state/elto-waybar-bridge.log | tail -2; cat $RTD/more.json"
shot /tmp/p7a.ppm wb_15
$S "pkill -f '[s]leep 1000'; sleep 5; grep -a config ~/.local/state/elto-waybar-bridge.log | tail -1; pgrep -c foot"
shot /tmp/p7b.ppm wb_closed
echo "== P8 CPU/RSS with 5 windows 60s"
for n in 1 2 3 4 5; do mk c$n; done; sleep 4
$S 'top -b -n 8 -d 8 -w 160 | grep -E "^%Cpu|waybar|python3" | tail -24; ps -o pid,rss,cmd -C waybar | cut -c1-90; ps -o pid,rss,cmd -C python3 | grep bridge | cut -c1-90; grep -m1 "model name" /proc/cpuinfo; nproc'
echo "== P9 themes"
th dark; shot /tmp/p9a.ppm wb_dark
th custom; shot /tmp/p9b.ppm wb_custom
$S "grep -ai 'css\|parse\|error\|critical\|warn' ~/.local/state/elto-waybar.log | sort | uniq -c | head -8"
echo "== P10 positions"
for p in top_show top_hidden left right bottom; do th $p; shot /tmp/pp_$p.ppm wb_pos_$p; done
$S "grep -a margin ~/.config/elto/waybar/config.jsonc; grep -ai 'error\|critical' ~/.local/state/elto-waybar.log | sort | uniq -c | head -5"
echo "== P11 option elto from theme"
$S "cp /tmp/th_elto.json ~/.config/elto/theme.json; $BE waybar; $BE; echo exit=\$?; sleep 3; pgrep -c waybar; $BE status"
shot /tmp/p11.ppm wb_optelto
echo done
