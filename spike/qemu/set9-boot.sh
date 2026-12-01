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
echo "== provision full session"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/ 2>&1 | tail -2
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito ttf-ibm-plex systemsettings plasma-workspace plasma-desktop kscreen plasma-pa plasma-nm bluedevil print-manager kinfocenter base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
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
for k in d e v p a s s ret; do key $k; done; sleep 30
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

# ---- set9: v9 ElToApps icon theme in launcher/taskbar, deco measurement with a fixed-size window, appIcon log, strace check, QS/power zoom
sm() { rm -f /tmp/s.ppm; qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"/tmp/s.ppm\"}}" >/dev/null; convert /tmp/s.ppm -resize 1280x800 /tmp/$1.png; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; }
smc() { convert /tmp/s.ppm -gravity "$3" -crop "$2" +repage -filter point -resize "${4:-300}%" /tmp/$1.png; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; }
$S 'sudo rm -f /usr/share/wayland-sessions/plasma*.desktop /usr/share/xsessions/plasma*.desktop; pkill -f "[w]elcome.qml"; sudo pacman -S --noconfirm --needed strace >/tmp/strace-i.log 2>&1; tail -1 /tmp/strace-i.log; strace -V | head -1; sleep 2'
OUT=$($S "$U kscreen-doctor -o 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -m1 -oE 'Output: [0-9]+ [^ ]+' | awk '{print \$3}'")
setmode() { $S "mkdir -p ~/.config/elto; printf '{\"options\":{\"mode\":\"$1\"}}' > ~/.config/elto/theme.json; sleep 3"; }
echo "I1 theme: $($S 'grep -A1 "^\[Icons\]" /etc/xdg/kdeglobals | tr "\n" " "; ls /usr/share/icons/ElToApps | tr "\n" " "; ls -la /usr/share/icons/ElToApps/scalable/apps | head -40 | tr "\n" "|"')"
echo "I1 gtk cache: $($S 'ls /usr/share/icons/ElToApps/icon-theme.cache 2>&1; ls /usr/share/applications | grep -iE "kate|dolphin|kcalc|gwenview|foot|konsole|systemsettings" | tr "\n" " "; grep -h "^Icon=" /usr/share/applications/org.kde.kate.desktop /usr/share/applications/foot.desktop /usr/share/applications/org.kde.dolphin.desktop /usr/share/applications/org.kde.kcalc.desktop 2>&1 | tr "\n" " "')"
# 1. launcher + taskbar with real apps open, v9 icon theme
setmode light
$S "$U kscreen-doctor output.$OUT.scale.1 2>&1 | head -1"; sleep 5
for a in kate dolphin kcalc gwenview; do $S "$U sh -c 'nohup $a >/tmp/${a}_d.log 2>&1 </dev/null &'"; sleep 5; done
$S "$U sh -c 'nohup foot >/tmp/foot_d.log 2>&1 </dev/null &'"; sleep 4
sm s9_apps_light_1
smc s9_barz_light_1 640x70+0+0 SouthWest 250
$S "$U quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml ipc call drawer toggle 2>&1 | head -2"; sleep 4
sm s9_drawer_light_1
$S "$U quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml ipc call drawer toggle 2>&1 | head -2"; sleep 1
$S 'pkill -x kate; pkill -x dolphin; pkill -x kcalc; pkill -x gwenview; pkill -x foot; true'; sleep 3
echo "I1 log: $($S "grep -a -iE 'ELTONOTIF|icon' /home/dev/.local/state/elto-session.log 2>/dev/null | tail -5 | cut -c1-200 | tr '\n' '|'")"
# 2. decoration measurement with a fixed-size window (foot 80x20 chars), all scales, light/dark
for sc in 1 1.25 1.5; do
  $S "$U kscreen-doctor output.$OUT.scale.$sc 2>&1 | head -1"; sleep 6
  for m in light dark; do
    setmode $m
    $S "$U sh -c 'nohup foot --window-size-chars=80x20 >/tmp/foot_d.log 2>&1 </dev/null &'"; sleep 5
    sm s9_deco_${m}_$sc
    smc s9_decoz_${m}_$sc 200x120+0+0 NorthWest 400
    $S 'pkill -x foot; true'; sleep 2
  done
done
# 3. notifications appIcon (log) + quick settings and power menu zoom at 125/150
for sc in 1.25 1.5; do
  $S "$U kscreen-doctor output.$OUT.scale.$sc 2>&1 | head -1"; sleep 6
  setmode light
  $S "$U notify-send -a Kate -i kate 'Kate' 'appIcon check'"; sleep 2
  $S "$U gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify Kate 0 kate 'gdbus' 'app_icon param kate' '[]' '{}' 5000 2>&1 | head -2"; sleep 2
  sm s9_notif_light_$sc
  smc s9_notifz_light_$sc 440x130+0+30 NorthEast 300
  $S 'sleep 7'
  $S "$U quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml ipc call quickdrawer toggle 2>&1 | head -2"; sleep 3
  sm s9_qs_light_$sc
  smc s9_qsz_light_$sc 460x200+0+30 NorthEast 300
  $S "$U quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml ipc call quickdrawer toggle 2>&1 | head -2"; sleep 1
  $S "$U quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml ipc call powermenu toggle 2>&1 | head -2"; sleep 3
  sm s9_power_light_$sc
  smc s9_powerz_light_$sc 460x300+0+30 NorthEast 300
  $S "$U quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml ipc call powermenu toggle 2>&1 | head -2"; sleep 1
done
echo "I2 notif log: $($S "grep -a ELTONOTIF /home/dev/.local/state/elto-session.log 2>/dev/null | tail -6 | cut -c1-300 | tr '\n' '|'")"
# 4. strace attach check
$S "rm -f /tmp/ft_chk.log; $U strace -f -qq -e trace=openat -o /tmp/ft_chk.log timeout 6 quickshell -p /opt/elto-session/elto-control/Main.qml >/dev/null 2>&1 </dev/null; true"
echo "FT chk: lines=$($S 'wc -l < /tmp/ft_chk.log') first=$($S 'head -2 /tmp/ft_chk.log | cut -c1-150 | tr "\n" "|"') icons=$($S 'grep -a -c "/usr/share/icons" /tmp/ft_chk.log') own=$($S 'grep -a -c "/opt/elto-session/icons\|elto-control/icons" /tmp/ft_chk.log')"
