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
S="timeout 90 sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222 dev@127.0.0.1"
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
$S 'sudo pacman -Syu --noconfirm --needed waybar sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito base-devel wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker python ffmpeg qt6-multimedia qt6-imageformats polkit polkit-kde-agent >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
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


pxe() { echo "-- poll"; $S 'pgrep -a quickshell | cut -c1-90; pgrep -a polkit | cut -c1-90'; }
echo root:devpass | $S "sudo chpasswd" ; $S "sudo passwd -S root"
sleep 25
$S "setsid $ENVU /usr/lib/polkit-kde-authentication-agent-1 >/tmp/pka.log 2>&1 </dev/null &"; sleep 2
echo "== STEP5a"
EW=/tmp/repo/elto-worlds/elto-world; NG=/tmp/repo/elto-worlds/worlds/night-garden
$S "$ENVU python3 $EW apply $NG 2>&1 | grep -a '\"ok\"'"
sleep 8
$S "pkill -f [w]elcome"; $S "setsid $ENVU konsole >/tmp/kon.log 2>&1 </dev/null &"; sleep 8
QI="$ENVU quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call quickdrawer toggle"
WD=/home/dev/.config/elto/wallpapers
$S "ls -la $WD; which convert magick; cd $WD; M=\$(ls | head -1); echo main=\$M; (convert \$M -negate a.jpg || cp \$M a.jpg); (convert \$M -resize 50% b.png || cp \$M b.png); cp \$M c.jpeg; cp \$M anim.gif; cp \$M ..x.png; ls -la; grep -a wallpaper /home/dev/.config/elto/theme.json | head -3"
QP="$ENVU quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call wallpaper toggle"
$S "$QI 2>&1 | tail -2"; sleep 3; shot /tmp/e1.ppm ar3_en_drawer
$S "$QI 2>&1 | tail -2"; sleep 2
$S 'mkdir -p ~/.config/elto; echo "{\"language\":\"ar_EG\"}" > ~/.config/elto/control.json'; sleep 3
shot /tmp/e2.ppm ar3_ar_desktop
$S "$QI 2>&1 | tail -2"; sleep 3; shot /tmp/e3.ppm ar3_ar_drawer
click 1234 82; sleep 2; shot /tmp/e4.ppm ar3_ar_power
click 825 413; sleep 2; shot /tmp/e5.ppm ar3_ar_windows
$S "$QI 2>&1 | tail -2"; sleep 2
$S "$QP 2>&1 | tail -2"; sleep 4; shot /tmp/e6.ppm ar3_ar_picker
click 640 790; sleep 2
$S "mkdir -p /tmp/wp-away; mv $WD/* /tmp/wp-away/ 2>&1 | tail -1"; sleep 2
$S "$QP 2>&1 | tail -2"; sleep 3; shot /tmp/e7.ppm ar3_ar_picker_empty
click 640 790; sleep 1
$S 'rm -f ~/.config/elto/control.json'; sleep 3
$S "$QI 2>&1 | tail -2"; sleep 3; shot /tmp/e8.ppm ar3_en_back
$S "pgrep -a quickshell | cut -c1-100; grep -a -i 'error\|ReferenceError\|TypeError\|is not a type\|Lang' ~/.local/state/elto-session.log | tail -8 | cut -c1-220"
echo done
