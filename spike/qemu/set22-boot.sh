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
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito ttf-ibm-plex systemsettings plasma-workspace plasma-desktop kscreen plasma-pa plasma-nm bluedevil print-manager kinfocenter base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python imagemagick >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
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



# ---- set22: Trail finish: real framed thumbnails, QP list view (sort), tags write, 1120 path bar, 125/150% scaling
sm() { rm -f /tmp/s.ppm; qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"/tmp/s.ppm\"}}" >/dev/null; convert /tmp/s.ppm -resize 1280x800 /tmp/$1.png; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; }
$S 'sudo rm -f /usr/share/wayland-sessions/plasma*.desktop /usr/share/xsessions/plasma*.desktop; pkill -f "[w]elcome.qml"; sleep 2'
OUT=$($S "$U kscreen-doctor -o 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -m1 -oE 'Output: [0-9]+ [^ ]+' | awk '{print \$3}'")
setmode() { $S "mkdir -p ~/.config/elto; printf '{\"options\":{\"mode\":\"$1\"}}' > ~/.config/elto/theme.json; sleep 3"; }
$S "printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > ~/.config/kscreenlockerrc"
$S "$U kscreen-doctor output.$OUT.scale.1 2>&1 | head -1"; sleep 5
$S 'mkdir -p ~/Demo/Projects ~/Demo/Photos; cd ~/Demo; printf "x" > Notes.txt; printf "# r" > README.md; printf "%%PDF-1.4" > Budget.pdf; printf "PK" > backup.zip; printf "doc" > letter.odt; printf "x" > data.bin; convert -size 320x200 gradient:orange-navy sunrise.png; convert -size 200x140 plasma:blue-yellow meadow.jpg; ls -la ~/Demo; mkdir -p ~/.config/elto; echo eyJmaWxlcyI6eyIvaG9tZS9kZXYvRGVtby9CdWRnZXQucGRmIjpbIldvcmsiLCJJbXBvcnRhbnQiXSwiL2hvbWUvZGV2L0RlbW8vTm90ZXMudHh0IjpbIldvcmsiXX19 | base64 -d > ~/.config/elto/tags.json; cat ~/.config/elto/tags.json'
for m in light dark; do
  setmode $m
  $S "$U sh -c 'TRAIL_START=/home/dev/Demo ELTO_GEO_DEBUG=2 nohup quickshell -p /opt/elto-session/elto-files/trail.qml >/tmp/trail.log 2>&1 </dev/null &'"; sleep 9
  sm s22_${m}_grid
  click 480 360; sleep 1; sm s22_${m}_sel
  click 1088 152; sleep 1.5; sm s22_${m}_pane
  BEFORE="$($S 'cat ~/.config/elto/tags.json' | tr -d '\n')"
  echo "T22 tags before click $m: $BEFORE"
  sleep 3   # ELTO_GEO_DEBUG=2 timer toggles the Work tag on the selected file 1.5s after the pane opens
  echo "T22 tags after chip trigger $m: $($S 'cat ~/.config/elto/tags.json' | tr -d '\n')"
  sm s22_${m}_tagclick
  click 824 152; sleep 1.2   # pane open shifts the toolbar left by the pane width: det toggle is now at 824
  click 1048 152; sleep 1.5; sm s22_${m}_list   # pane closed again: toolbar full width, list segment back at 1048
  click 860 210; sleep 1.5; sm s22_${m}_listsort
  echo "T22 log $m: $($S "grep -a -iE 'warn|error|Cannot|not found' /tmp/trail.log | sort | uniq -c | sort -rn | head -8 | cut -c1-180 | tr '\n' '|'")"
  $S 'pkill -f elto-files/trail.qml; true'; sleep 2
done
setmode light
$S "$U sh -c 'TRAIL_START=/home/dev/Demo ELTO_GEO_DEBUG=2 nohup quickshell -p /opt/elto-session/elto-files/trail.qml >/tmp/trail.log 2>&1 </dev/null &'"; sleep 9
click 1048 152; sleep 1.5
for sc in 1.25 1.5; do
  $S "$U kscreen-doctor output.$OUT.scale.$sc 2>&1 | head -1"; sleep 6
  sm s22_scale_$sc
done
$S "$U kscreen-doctor output.$OUT.scale.1 2>&1 | head -1"; sleep 5
sm s22_scale_back
echo "T22 done"
