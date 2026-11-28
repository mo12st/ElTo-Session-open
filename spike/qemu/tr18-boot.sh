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
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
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
echo "== default dock"
$S 'qmlfile=/opt/elto-session/panel-widgets/DockWindow.qml; ls /opt/elto-session/panel-widgets | grep -i dock; find / -name "*.qmltypes" 2>/dev/null | xargs grep -l BackgroundEffect 2>/dev/null | head -3; pacman -Q quickshell kwin'
shot /tmp/k1.ppm dk1_default

echo "== relogin"
$S 'sudo loginctl terminate-user dev; sleep 3; sudo systemctl restart sddm; sleep 25; systemctl is-active sddm'
shot /tmp/pk0.ppm pk0_greeter
for k in d e v p a s s ret; do key $k; done; for i in $(seq 1 40); do $S 'pgrep -u dev quickshell >/dev/null' && break; sleep 5; done; sleep 5
$S 'pkill -f [w]elcome.qml; sleep 2; pgrep -a quickshell | cut -c1-80'
echo "== TRAIL v1"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
$S 'sudo pacman -S --noconfirm --needed udisks2 xdg-utils 2>&1 | tail -1; sudo systemctl start udisks2; sudo install -d /opt/elto-session; sudo rm -rf /opt/elto-session/elto-files; sudo cp -r /tmp/repo/elto-files /opt/elto-session/elto-files; ls /opt/elto-session/elto-files | head -20; lsblk -o NAME,SIZE,RM,TRAN,LABEL,FSTYPE,MOUNTPOINT; pacman -Q quickshell'
cat > /tmp/t0.sh <<'EOS'
for s in $(loginctl list-sessions --no-legend | awk '$3=="dev"{print $1}'); do [ "$(loginctl show-session $s -p Type --value)" = wayland ] && S=$s; done
SCOPE=$(loginctl show-session $S -p Scope --value); echo $$ > /sys/fs/cgroup/user.slice/user-1000.slice/$SCOPE/cgroup.procs
D=$(lsblk -nrpo NAME,LABEL | awk '$2=="Backup"{print $1}'); echo usbdev=$D
sudo -u dev udisksctl mount -b $D 2>&1
sudo -u dev mkdir -p /home/dev/Documents/"Garden plan" /home/dev/Documents/Letters /home/dev/Documents/Recipes /home/dev/Downloads /home/dev/Pictures /home/dev/Music /home/dev/Videos
sudo -u dev sh -c 'cd /home/dev/Documents; echo hello > Notes.md; echo lease > Lease.txt; printf "%%PDF-1.4\n" > Lease.pdf; echo z > Backup.zip; echo a > /home/dev/Downloads/a.txt'
sudo -u dev env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus HOME=/home/dev TRAIL_START=$1 setsid quickshell -p /opt/elto-session/elto-files/trail.qml > /tmp/trail.log 2>&1 < /dev/null &
sleep 18
EOS

$SC /tmp/t0.sh dev@127.0.0.1:/tmp/
shot_n() { shot /tmp/$1.ppm $1; }
keyc() { # combo of qcodes
python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"send-key","arguments":{"keys":[{"type":"qcode","data":k} for k in sys.argv[1:]]}})+"\n");f.flush();f.readline()
PY
sleep 1; }
typ() { for c in $(echo "$1" | sed 's/./& /g'); do case $c in " ") keyc spc;; [A-Z]) keyc shift $(echo $c|tr A-Z a-z);; .) keyc dot;; *) keyc $c;; esac; done; }
fs() { echo "-- FS $1"; $S 'ls -la --time-style=+ ~/Documents ~/Documents/Letters ~/.local/share/Trash/files ~/.local/share/Trash/info 2>&1 | grep -v "^total" | cut -c1-120'; }
$S 'pkill -f [w]elcome.qml; sudo bash /tmp/t0.sh /home/dev/Documents; grep -a -v "Unable to assign" /tmp/trail.log | head -10; pgrep -a quickshell | cut -c1-90'
fs 0_before
shot_n fo0_documents

rc() { rclick $1 $2; sleep 2; }
echo "== #87 archives"
click 825 435; sleep 1; keyc ret; sleep 3; shot_n k1_zip; keyc backspace; sleep 2
click 705 435; sleep 1; keyc ret; sleep 3; shot_n k2_targz; keyc backspace; sleep 2
echo "== #93 compress dialog"
rc 464 435; click 494 480; sleep 2; shot_n k3_compress; keyc esc; sleep 1
echo "== #97 ctrl+L"
click 900 640; sleep 1; keyc ctrl l; sleep 1; typ /etc; shot_n k4a_typed; keyc ret; sleep 3; shot_n k4_ctrl_l; keyc alt left; sleep 2
echo "== #98 trash, restore"
click 464 435; sleep 1; keyc delete; sleep 2; keyc ret; sleep 3; shot_n k5_trashed
$S 'ls ~/.local/share/Trash/files 2>&1; ls ~/Documents | head -20'
click 274 364; sleep 3; shot_n k6_trash_page
click 466 334; sleep 1; rc 466 334; shot_n k7_trash_ctx
click 496 350; sleep 3; shot_n k8_restored
$S 'echo after-restore; ls ~/.local/share/Trash/files 2>&1; ls ~/Documents | head -20'
rc 900 600; shot_n k9_trash_bg; keyc esc; sleep 1
echo "== #84 tabs"
click 294 251; sleep 2; click 552 172; sleep 2; shot_n k10_plus; keyc ctrl t; sleep 2; shot_n k11_ctrl_t
echo "== #96 computer + mount"
click 300 174; sleep 3; click 667 534; sleep 4; shot_n k12_mount
$S 'findmnt -rn | grep -i -E "media|run/media" | head -3'
echo "== #86 default fm"
$S 'ls -l /etc/xdg/mimeapps.list; head -4 /etc/xdg/mimeapps.list; gio mime inode/directory 2>&1 | head -3'
$S "$U sh -c 'cd ~; gio open ~/Downloads'" ; sleep 8; shot_n k13_gioopen
$S 'pgrep -a quickshell | cut -c1-140'
echo "== #101 worlds corners"
shot_n c0_default
relaunch() { $S 'pkill -u dev -f [t]rail.qml; sleep 2'; $S "echo '$1' > ~/.config/elto/theme.json"; $S 'sudo bash /tmp/t0.sh /home/dev/Documents' >/dev/null 2>&1; sleep 4; shot_n $2; }
relaunch '{"shape":{"cardArt":"w95","radiusWindow":4,"radiusCard":2}}' c1_w95
relaunch '{"shape":{"cardArt":"aero","radiusWindow":16,"radiusCard":10},"options":{"glass":true}}' c2_aero
relaunch '{"shape":{"cardArt":"band","radiusWindow":10,"radiusCard":6}}' c3_band
$S 'gio trash --list 2>&1 | head -5'
