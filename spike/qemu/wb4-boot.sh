#!/bin/bash
# SPIKE wb4: does a KWin binary plugin give stock Waybar a window list on our session?
# Builds mmsimpulse's kwin/plugins module inside a throwaway VM (nothing from it is committed),
# then runs stock Waybar's wlr/taskbar on the ElTo KWin session. Also re-tests the script bridge.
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
  if sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -p 2222 dev@127.0.0.1 'echo SSH-UP' 2>/dev/null; then echo "booted in $(( $(date +%s) - START )) s with $ACCEL"; break; fi
  sleep 8
done
S="sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222 dev@127.0.0.1"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"

shot() { rm -f "$1"; python3 - "$1" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"screendump","arguments":{"filename":sys.argv[1]}})+"\n");f.flush();print(f.readline().strip())
PY
convert "$1" -resize 90% -colors 160 /tmp/$2.png 2>&1; ls -la /tmp/$2.png; echo "===== BEGIN-SHOT $2"; base64 -w0 /tmp/$2.png; echo; }
qmp() { python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
for a in sys.argv[1:]:
    f.write(a+"\n");f.flush();print(f.readline().strip())
PY
}
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }
move() { qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"abs","data":{"axis":"x","value":'$(($1*32767/1280))'}},{"type":"abs","data":{"axis":"y","value":'$(($2*32767/800))'}}]}}' >/dev/null; sleep 1; }
click() { move $1 $2
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":true,"button":"left"}}]}}' >/dev/null; sleep 0.3
qmp '{"execute":"input-send-event","arguments":{"events":[{"type":"btn","data":{"down":false,"button":"left"}}]}}' >/dev/null; sleep 2; }

echo "== provision"
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python wayland-utils cmake extra-cmake-modules wlr-protocols git >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
sudo pacman -S --noconfirm --needed plasma5support 2>&1 | tail -1
sudo pacman -S --noconfirm --needed waybar >/tmp/wb.log 2>&1; tail -1 /tmp/wb.log; pacman -Q waybar kwin cmake'
echo "== A. build the KWin plugin (mmsimpulse kwin/plugins, built here only, not committed)"
$S 'cd /tmp && git clone -q --depth 1 https://github.com/mahirsn/mmsimpulse mm && du -sh mm && ls /usr/include/kwin | head -5; ls /usr/include/kwin | wc -l'
$S 'T0=$(date +%s); cmake -S /tmp/mm/kwin-mmsimpulse -B /tmp/mm/b -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr > /tmp/plug-cmake.log 2>&1; echo "cmake rc=$?"; tail -40 /tmp/plug-cmake.log; cmake --build /tmp/mm/b -j2 > /tmp/plug-build.log 2>&1; echo "build rc=$?"; T1=$(date +%s); echo "BUILD_SECONDS=$((T1-T0))"; tail -30 /tmp/plug-build.log; find /tmp/mm/b -name "*.so" -exec ls -la {} \;'
$S 'sudo cmake --install /tmp/mm/b >/tmp/plug-install.log 2>&1; echo "install rc=$?"; tail -5 /tmp/plug-install.log; P=$(qtpaths6 --query QT_INSTALL_PLUGINS 2>/dev/null || echo /usr/lib/qt6/plugins); echo PLUGINS=$P; ls -la $P/kwin/plugins/ 2>&1; pacman -Qo $P/kwin/plugins/*.so 2>&1 | tail -2'
echo "== B. install the ElTo session and log in (KWin loads the plugin at start)"
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/ 2>&1 | tail -1
$S 'mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo && sudo bash /tmp/repo/session/install.sh 2>&1 | tail -3
sudo systemctl disable --now getty@tty1 >/dev/null 2>&1; sudo systemctl enable sddm 2>&1 | tail -1; sudo systemctl start sddm; sleep 30; systemctl is-active sddm'
shot /tmp/v1.ppm t0_greeter
for k in d e v p a s s ret; do key $k; done
for i in $(seq 1 40); do $S 'pgrep -u dev quickshell >/dev/null' && break; sleep 5; done; sleep 6
$S 'pgrep -a kwin_wayland | cut -c1-70'
shot /tmp/v2.ppm t1_session
U='sudo -u dev WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus'
echo "== C. which protocols does KWin advertise now"
$S "$U sh -c 'wayland-info > /tmp/wl.txt 2>&1'"
$S 'grep -c "^interface" /tmp/wl.txt; echo "-- layer shell:"; grep -A2 "zwlr_layer_shell" /tmp/wl.txt | head -4; echo "-- window list / workspaces / kde:"; grep -E "foreign_toplevel|ext_workspace|plasma_window_management|ext_foreign" /tmp/wl.txt; echo "-- all zwlr and ext:"; grep -E "interface: .(zwlr|ext_|org_kde)" /tmp/wl.txt | sort | head -40'

echo "== D. stock Waybar taskbar on this KWin"
$S "$U sh -c 'setsid foot > /tmp/f1.log 2>&1 < /dev/null &'"; sleep 3
$S "$U sh -c 'setsid foot > /tmp/f2.log 2>&1 < /dev/null &'"; sleep 3
$S "$U sh -c 'setsid waybar -c /tmp/repo/spike/waybar/taskbar.json -s /tmp/repo/spike/waybar/status.css > /tmp/wb-task.log 2>&1 < /dev/null &'"; sleep 8
$S 'pgrep -u dev -a waybar | cut -c1-80; echo "-- log:"; head -25 /tmp/wb-task.log; echo "-- rss:"; for p in $(pgrep -u dev -x waybar); do grep VmRSS /proc/$p/status; done'
shot /tmp/v3.ppm t2_stock_taskbar
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/before.txt 2>&1'"; $S 'grep state /tmp/before.txt'
click 20 16; click 60 16
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/after.txt 2>&1'"; $S 'echo "-- after click on taskbar buttons:"; grep state /tmp/after.txt'
shot /tmp/v4.ppm t3_after_click
echo "== E. fullscreen with the bar up"
$S "$U sh -c 'wtype -k F11 2>/dev/null' || true"
click 640 400
qmp '{"execute":"send-key","arguments":{"keys":[{"type":"qcode","data":"meta_l"},{"type":"qcode","data":"f"}]}}' >/dev/null; sleep 3
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/fs.txt 2>&1'"; $S 'grep state /tmp/fs.txt'
shot /tmp/v5.ppm t4_fullscreen

echo "== F. script bridge instead of the plugin (same session)"
$S 'sudo pkill -u dev -x waybar; sleep 1; cp /tmp/repo/spike/waybar/status.json /tmp/wb-status.json; cp /tmp/repo/spike/waybar/wbactivate.sh /tmp/wbactivate.sh; chmod +x /tmp/wbactivate.sh; mkdir -p /tmp/wbstate; chmod 777 /tmp/wbstate'
$S "$U sh -c 'setsid python3 /tmp/repo/spike/waybar/bridge.py > /tmp/bridge.log 2>&1 < /dev/null &'"; sleep 6
$S "$U sh -c 'setsid waybar -c /tmp/wb-taskbar.json -s /tmp/repo/spike/waybar/status.css > /tmp/wb-bridge.log 2>&1 < /dev/null &'"; sleep 8
$S 'echo "-- bridge log:"; head -12 /tmp/bridge.log; echo "-- modules:"; grep -A6 modules-left /tmp/wb-taskbar.json | head -10; echo "-- state:"; for f in /tmp/wbstate/*.json; do echo "$f: $(cat $f)"; done; pgrep -u dev -a waybar | cut -c1-70'
shot /tmp/v6.ppm t5_bridge
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/b2.txt 2>&1'"; $S 'grep state /tmp/b2.txt | tail -4'
click 70 16
$S "$U sh -c 'timeout 3 elto-windowlist > /tmp/b3.txt 2>&1'"; $S 'echo "-- after click:"; grep state /tmp/b3.txt | tail -4'
shot /tmp/v7.ppm t6_bridge_click
echo "== G. numbers"
$S 'df -h / | tail -1; pacman -Qi waybar gtk3 gtkmm3 | grep -E "^(Name|Installed Size)"; ls -la $(qtpaths6 --query QT_INSTALL_PLUGINS)/kwin/plugins/ 2>&1; du -sh /tmp/mm 2>/dev/null'
