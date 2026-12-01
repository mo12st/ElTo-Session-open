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

# ---- set4: QP default (no user theme), real greeter B login proof, plasmashell guard, scaling, lock B
sm() { rm -f /tmp/s.ppm; qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"/tmp/s.ppm\"}}" >/dev/null; convert /tmp/s.ppm -resize 960x600 /tmp/$1.png; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; }
keys2() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"},{\"type\":\"qcode\",\"data\":\"$2\"}]}}" >/dev/null; sleep 0.8; }
echo "GREETERPROOF conf: $($S 'cat /etc/sddm.conf.d/elto.conf | tr "\n" " "; ls /usr/share/sddm/themes | tr "\n" " "')"
echo "GREETERPROOF session: $($S 'for s in $(loginctl list-sessions --no-legend | cut -d" " -f1); do loginctl show-session $s -p Name -p Type -p Class -p State | tr "\n" " "; done')"
echo "GREETERPROOF sddm log: $($S 'sudo journalctl -u sddm --no-pager | grep -aiE "auth|login|session|qml|error|greeter" | tail -12 | cut -c1-200 | tr "\n" "|"')"
sm s4_session_welcome
$S 'sudo rm -f /usr/share/wayland-sessions/plasma*.desktop /usr/share/xsessions/plasma*.desktop; sleep 1'
$S 'sudo pacman -S --noconfirm --needed pipewire pipewire-pulse wireplumber libpulse >/tmp/pw.log 2>&1; tail -1 /tmp/pw.log'
$S "$U systemctl --user start pipewire pipewire-pulse wireplumber; sleep 4; $U pactl load-module module-null-sink sink_name=elto_null 2>&1; $U pactl set-default-sink elto_null"
$S 'pkill -f "[w]elcome.qml"; sleep 2'
sm s4_desktop_qp
echo "== plasmashell guard"
$S "$U sh -c 'ELTO_CONTROL_PAGE=system nohup elto-control >/tmp/ctl_sys.log 2>&1 </dev/null &'"; sleep 9
echo "NOPLASMA: $($S 'elto-check-no-plasmashell 2>&1; echo exit=$?; pgrep -a plasmashell || echo plasmashell-absent; pgrep -a quickshell | cut -c1-100' | tr '\n' '|')"
sm s4_panel_settings_noplasma
echo "== focus ring: Tab onto rows"
keys2 tab tab; keys2 tab tab; sleep 1
sm s4_focus_ring
echo "QMLLOG system: $($S "grep -aiE 'error|undefined|not a type|cannot|WARN' /tmp/ctl_sys.log | head -6 | cut -c1-200 | tr '\n' '|'")"
$S 'pkill -f "[q]uickshell -p /opt/elto-session/elto-control"; true'; sleep 1
echo "== Trail + Welcome + panel + Settings together"
$S "$U sh -c 'nohup quickshell -p /opt/elto-session/welcome/welcome.qml >/tmp/wel.log 2>&1 </dev/null &'"; sleep 6
$S "$U sh -c 'TRAIL_START=/home/dev nohup quickshell -p /opt/elto-session/elto-files/trail.qml >/tmp/trail.log 2>&1 </dev/null &'"; sleep 8
$S "$U sh -c 'nohup elto-control >/tmp/ctl_home.log 2>&1 </dev/null &'"; sleep 8
sm s4_together
echo "QMLLOG trail: $($S "grep -aiE 'error|undefined|not a type|cannot|WARN' /tmp/trail.log | head -4 | cut -c1-200 | tr '\n' '|'")"
echo "QMLLOG welcome: $($S "grep -aiE 'error|undefined|not a type|cannot|WARN' /tmp/wel.log | head -4 | cut -c1-200 | tr '\n' '|'")"
$S 'pkill -f "[q]uickshell -p /opt/elto-session/(welcome|elto-files|elto-control)"; pkill -f "[w]elcome.qml"; pkill -f "[t]rail.qml"; pkill -f "[e]lto-control"; true'; sleep 2
echo "== scaling 125 and 150"
OUT=$($S "$U kscreen-doctor -o 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -m1 -oE 'Output: [0-9]+ [^ ]+' | awk '{print \$3}'")
echo "OUTPUT=$OUT"
for sc in 1.25 1.5; do
  $S "$U kscreen-doctor output.$OUT.scale.$sc 2>&1 | head -2"; sleep 5
  $S "$U sh -c 'nohup elto-control >/tmp/ctl_sc.log 2>&1 </dev/null &'"; sleep 9
  sm s4_scale_$sc
  echo "QMLLOG scale $sc: $($S "grep -aiE 'error|undefined|not a type|cannot' /tmp/ctl_sc.log | head -3 | cut -c1-160 | tr '\n' '|'")"
  $S 'pkill -f "[q]uickshell -p /opt/elto-session/elto-control"; pkill -f "[e]lto-control"; true'; sleep 1
done
$S "$U kscreen-doctor output.$OUT.scale.1 2>&1 | head -1"; sleep 4
echo "== Trail in situ (type patch, Open With)"
$S "$U sh -c 'mkdir -p /home/dev/Docs && echo hi > /home/dev/Docs/notes.txt; TRAIL_START=/home/dev/Docs nohup quickshell -p /opt/elto-session/elto-files/trail.qml >/tmp/trail2.log 2>&1 </dev/null &'"; sleep 9
sm s4_trail
rclick 300 230; sleep 2
sm s4_trail_menu
echo "QMLLOG trail2: $($S "grep -aiE 'error|undefined|not a type|cannot|TypeError' /tmp/trail2.log | head -4 | cut -c1-200 | tr '\n' '|'")"
echo "OPENWITH helper: $($S "python3 /opt/elto-session/elto-files/trail-helper.py openwith /home/dev/Docs/notes.txt 2>&1 | head -c 400")"
$S 'pkill -f "[t]rail.qml"; true'; sleep 1
echo "== lock screen variant B"
$S "$U busctl --user call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver Lock 2>&1; sleep 8"
sm s4_lock_B
echo "LOCKLOG: $($S "journalctl --user -n 300 --no-pager | grep -aiE 'ELTOLOCK|lockscreen|hijri|kscreenlocker|qml'  | tail -6 | cut -c1-200 | tr '\n' '|'")"
$S 'pgrep -a "kwin|quickshell" | cut -c1-80; free -m | head -2; date'
