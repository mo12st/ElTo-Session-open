#!/bin/bash
# Throwaway CI VM: Arch cloud image, password login for a throwaway user, no keys, no network exposure beyond the runner.
# SPIKE wb2: Waybar on the ElTo KWin session - does it draw, what can it see, what does a
# window list cost without patching KWin. Data only, no repo change.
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

shot() { rm -f "$1"; python3 - "$1" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"screendump","arguments":{"filename":sys.argv[1]}})+"\n");f.flush();print(f.readline().strip())
PY
convert "$1" -resize 90% -colors 160 /tmp/$2.png 2>&1; ls -la /tmp/$2.png; echo "===== BEGIN-SHOT $2 ====="; base64 -w0 /tmp/$2.png; echo; }
qmp() { python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
for a in sys.argv[1:]:
    f.write(a+"\n");f.flush();print(f.readline().strip())
PY
}
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }
combo() { local ks=""; for k in "$@"; do ks="$ks{\"type\":\"qcode\",\"data\":\"$k\"},"; done; ks="${ks%,}"; qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[$ks]}}" >/dev/null; sleep 1; }
move() { qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"abs","data":{"axis":"x","value":'$(($1*32767/1280))'}},{"type":"abs","data":{"axis":"y","value":'$(($2*32767/800))'}}]}}' >/dev/null; sleep 1; }
click() { move $1 $2
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":true,"button":"left"}}]}}' >/dev/null; sleep 0.3
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":false,"button":"left"}}]}}' >/dev/null; sleep 2; }

echo "== provision full session + waybar"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/ 2>&1 | tail -2
$S 'df -h / | tail -1; sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python wayland-utils >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log; df -h / | tail -1
sudo pacman -S --noconfirm --needed plasma5support 2>&1 | tail -2'
$S 'echo "== disk before waybar"; df -B1 / | tail -1; pacman -Q | wc -l'
$S 'sudo pacman -S --noconfirm --needed waybar >/tmp/wb-install.log 2>&1; tail -3 /tmp/wb-install.log; pacman -Q waybar gtk3 gtkmm3 gtk-layer-shell libdbusmenu-gtk3 2>&1; echo "== installed sizes"; pacman -Qi waybar gtk3 gtkmm3 gtk-layer-shell libdbusmenu-gtk3 2>/dev/null | grep -E "^(Name|Installed Size)"; echo "== disk after waybar"; df -B1 / | tail -1; waybar --version 2>&1 | head -2'
$S 'mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo && sudo bash /tmp/repo/session/install.sh 2>&1 | tail -5
ls -la /usr/local/bin/elto-session /usr/local/bin/elto-windowlist /usr/share/wayland-sessions/elto.desktop
sudo systemctl disable --now getty@tty1 2>&1 | tail -1
sudo systemctl enable sddm 2>&1 | tail -1
sudo systemctl start sddm; sleep 30
systemctl is-active sddm; cat /etc/sddm.conf.d/elto.conf'
shot /tmp/vm1.ppm s0_greeter
echo "== login"
for k in d e v p a s s ret; do key $k; done
for i in $(seq 1 40); do $S 'pgrep -u dev quickshell >/dev/null' && break; sleep 5; done; sleep 6
$S 'pgrep -a kwin_wayland | cut -c1-70; pgrep -a quickshell | cut -c1-90; pgrep -af elto-windowlist | cut -c1-80'
shot /tmp/vm2.ppm s1_elto_session
U='sudo -u dev WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus'

echo "== A. what globals does KWin advertise"
$S "$U sh -c 'wayland-info > /tmp/wl-info.txt 2>&1'"
$S 'echo "-- layer shell / toplevel / workspace / kde window mgmt:"; grep -E "^interface: (zwlr_layer_shell|zwlr_foreign_toplevel|ext_foreign_toplevel|ext_workspace|org_kde_plasma_window|org_kde_kwin|xdg_desktop)" /tmp/wl-info.txt; echo "-- layer-shell version:"; grep -A3 "interface: zwlr_layer_shell_v1" /tmp/wl-info.txt | head -5; echo "-- total interfaces:"; grep -c "^interface:" /tmp/wl-info.txt'

echo "== B. waybar status-only alongside the ElTo shell"
$S "$U sh -c 'setsid waybar -c /tmp/repo/spike/waybar/status.json -s /tmp/repo/spike/waybar/status.css > /tmp/wb-status.log 2>&1 < /dev/null &'"; sleep 8
$S 'pgrep -u dev -a waybar | cut -c1-90; echo "-- log:"; head -20 /tmp/wb-status.log; echo "-- rss:"; for p in $(pgrep -u dev -x waybar); do grep VmRSS /proc/$p/status; done'
cpu() { p=$1; t=$2; a=$(awk '{print $14+$15}' /proc/$p/stat); sleep $t; b=$(awk '{print $14+$15}' /proc/$p/stat); hz=$(getconf CLK_TCK); echo "CPUPCT pid=$p ${t}s $(( (b-a)*100/(hz*t) ))%"; }
$S "$(declare -f cpu); cpu \$(pgrep -u dev -x waybar | head -1) 20"
shot /tmp/vm3.ppm s2_waybar_status

echo "== C. stock wlr/taskbar module on KWin"
$S 'sudo pkill -u dev -x waybar; sleep 1'
$S "$U sh -c 'setsid waybar -c /tmp/repo/spike/waybar/taskbar.json -s /tmp/repo/spike/waybar/status.css > /tmp/wb-taskbar.log 2>&1 < /dev/null &'"; sleep 8
$S 'pgrep -u dev -a waybar | cut -c1-90; echo "-- log:"; head -40 /tmp/wb-taskbar.log'
shot /tmp/vm4.ppm s3_wlr_taskbar

echo "== D. does a client see the window list on KWin (elto-windowlist)"
$S "$U sh -c 'setsid foot > /tmp/foot1.log 2>&1 < /dev/null &'"; sleep 3
$S "$U sh -c 'setsid foot > /tmp/foot2.log 2>&1 < /dev/null &'"; sleep 3
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/wl-dump.txt 2>&1'"; $S 'grep -c "\"event\"" /tmp/wl-dump.txt; head -12 /tmp/wl-dump.txt'
shot /tmp/vm5.ppm s4_two_windows

echo "== E. bridge: one custom module per window, no KWin patch"
$S 'sudo pkill -u dev -x waybar; sleep 1; cp /tmp/repo/spike/waybar/status.json /tmp/wb-status.json; chmod +x /tmp/repo/spike/waybar/wbactivate.sh; cp /tmp/repo/spike/waybar/wbactivate.sh /tmp/wbactivate.sh; mkdir -p /tmp/wbstate; chmod 777 /tmp/wbstate'
$S "$U sh -c 'setsid waybar -c /tmp/wb-status.json -s /tmp/repo/spike/waybar/status.css > /tmp/wb-bridge-bar.log 2>&1 < /dev/null &'"; sleep 5
$S "$U sh -c 'setsid python3 /tmp/repo/spike/waybar/bridge.py > /tmp/bridge.log 2>&1 < /dev/null &'"; sleep 8
$S 'echo "-- bridge log:"; head -20 /tmp/bridge.log; echo "-- state:"; ls /tmp/wbstate; for f in /tmp/wbstate/*.json; do echo "$f: $(cat $f)"; done; echo "-- config modules-left:"; grep -A4 modules-left /tmp/wb-taskbar.json | head -8; pgrep -u dev -a waybar | cut -c1-80'
shot /tmp/vm6.ppm s5_bridge_buttons
$S "$(declare -f cpu); cpu \$(pgrep -u dev -f bridge.py | head -1) 20"

echo "== F. click the first window button, does focus move"
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/wl-before.txt 2>&1'"; $S 'grep -E "state" /tmp/wl-before.txt | tail -6'
click 70 16
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/wl-after.txt 2>&1'"; $S 'grep -E "state" /tmp/wl-after.txt | tail -6'
shot /tmp/vm7.ppm s6_after_click

echo "== G. fullscreen: does the bar get out of the way"
combo meta_l f
sleep 3
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/wl-fs.txt 2>&1'"; $S 'grep -E "state" /tmp/wl-fs.txt | tail -6'
shot /tmp/vm8.ppm s7_fullscreen
combo meta_l f; sleep 2

echo "== H. waybar top edge + ElTo dock/notch at once"
shot /tmp/vm9.ppm s8_coexist

echo "== I. clean up"
$S 'sudo pkill -u dev -f bridge.py; sudo pkill -u dev -x waybar; sudo pkill -u dev foot; sleep 2'
$S "$U sh -c 'setsid quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml > /tmp/qs9.log 2>&1 < /dev/null &'"; sleep 8
$S 'pgrep -u dev -a quickshell | cut -c1-80; head -5 /tmp/qs9.log'
shot /tmp/vm10.ppm s9_restored
echo "== J. numbers"
$S 'echo "-- disk total:"; df -h / | tail -1; echo "-- waybar stack:"; pacman -Qi waybar gtk3 gtkmm3 gtk-layer-shell | grep -E "^(Name|Installed Size)"; echo "-- session log tail:"; tail -6 ~/.local/state/elto-session.log 2>&1'
