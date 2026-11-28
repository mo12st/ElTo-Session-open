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
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }
$S "mkdir -p ~/.config/elto; echo {} > ~/.config/elto/theme.json"
sleep 5; for k in d e v p a s s ret; do key $k; done
for i in $(seq 1 40); do $S 'pgrep -u dev quickshell >/dev/null' && break; sleep 5; done; sleep 20
shot_n() { shot /tmp/$1.ppm $1; }
$S 'pkill -f welcome.qml; sleep 1'
setwp() { $S "mkdir -p ~/.config/elto/wallpapers; echo '{\"options\":{\"wallpaper\":\"$1\"}}' > ~/.config/elto/theme.json"; sleep 6; }
qscpu() { $S 'P=$(pgrep -u dev -f [q]uickshell | head -1); top -b -n 3 -d 4 -p $P | grep -a -E "quickshell" | tail -2'; }
echo "== tools"
$S 'sudo pacman -S --noconfirm --needed ffmpeg python-dbusmock 2>&1 | tail -2; pacman -Q qt6-multimedia ffmpeg python-dbusmock 2>&1; which ffmpeg'
$S 'cd ~/.config/elto 2>/dev/null || mkdir -p ~/.config/elto; mkdir -p ~/.config/elto/wallpapers; cd ~/.config/elto/wallpapers; ffmpeg -loglevel error -f lavfi -i testsrc=duration=6:size=640x360:rate=15 -y anim.gif; ffmpeg -loglevel error -f lavfi -i testsrc=duration=6:size=640x360:rate=15 -pix_fmt yuv420p -y anim.mp4; cp /opt/elto-session/wallpapers/$(ls /opt/elto-session/wallpapers | head -1) still.png 2>&1; ls -la; ls /opt/elto-session/wallpapers | head -3'
echo "== 5 baseline static (png)"
setwp still.png; shot_n w_s1; sleep 2; shot_n w_s2; echo "-- cpu static"; qscpu
echo "== 1 gif"
setwp anim.gif; shot_n w_g1; sleep 2; shot_n w_g2; echo "-- cpu gif"; qscpu
$S 'grep -a -i -E "ELTOWALL|AnimatedImage|wallpaper" ~/.local/state/elto-session.log /tmp/qs1.log | tail -5 | cut -c1-200'
echo "== 4a mp4 WITHOUT qt6-multimedia"
$S 'sudo pacman -Rdd --noconfirm qt6-multimedia qt6-multimedia-ffmpeg 2>&1 | tail -2; pacman -Q qt6-multimedia 2>&1; pgrep -u dev -x quickshell | wc -l'
$S 'sudo pkill -u dev quickshell; sleep 2'
$S "$U sh -c 'setsid quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml > /tmp/qs1.log 2>&1 < /dev/null &'"; sleep 12
setwp anim.mp4; shot_n w_vn1; sleep 2; shot_n w_vn2
$S 'grep -a -i -E "ELTOWALL|QtMultimedia" /tmp/qs1.log | tail -5 | cut -c1-200; pgrep -u dev -x quickshell | wc -l'
echo "== corrupt mp4 (without multimedia too)"
$S 'cd ~/.config/elto/wallpapers; head -c 3000 anim.mp4 > broken.mp4; printf "not a video" > junk.mp4'
setwp broken.mp4; shot_n w_c1; sleep 2; shot_n w_c2
$S 'pgrep -u dev -x quickshell | wc -l'
echo "== 2 mp4 WITH qt6-multimedia"
$S 'sudo pacman -S --noconfirm --needed qt6-multimedia qt6-multimedia-ffmpeg 2>&1 | tail -2; pacman -Q qt6-multimedia; pacman -Q | grep -i -E "qt6-multimedia|gst"'
$S 'sudo pkill -u dev quickshell; sleep 2'
$S "$U sh -c 'setsid quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml > /tmp/qs2.log 2>&1 < /dev/null &'"; sleep 12
$S 'cd ~/.config/elto/wallpapers; ffprobe -hide_banner anim.mp4 2>&1 | tail -6; ffmpeg -loglevel error -f lavfi -i testsrc=duration=6:size=640x360:rate=15 -c:v libx264 -pix_fmt yuv420p -y anim264.mp4 2>&1 | tail -2; ls -la *.mp4; ffprobe -hide_banner anim264.mp4 2>&1 | tail -4'
$S 'cd ~/.config/elto/wallpapers; ffmpeg -loglevel error -f lavfi -i testsrc=duration=5:size=640x360:rate=15 -c:v libvpx -b:v 1M -y t.webm 2>&1 | tail -2; ls -la t.webm; ffprobe -hide_banner t.webm 2>&1 | tail -3'
setwp t.webm; shot_n w_web1; sleep 2; shot_n w_web2; $S 'grep -a ELTOWALL /tmp/qs2.log | tail -4 | cut -c1-220'
setwp anim264.mp4; shot_n w_v1; sleep 2; shot_n w_v2; $S 'tail -5 /tmp/qs2.log | cut -c1-200'; echo "-- cpu mp4"; qscpu
$S 'grep -a -i -E "ELTOWALL|QtMultimedia|multimedia" /tmp/qs2.log | tail -5 | cut -c1-200; pgrep -u dev -x quickshell | wc -l'
echo "== corrupt mp4 WITH multimedia"
setwp broken.mp4; shot_n w_cm1; sleep 2; shot_n w_cm2; $S 'pgrep -u dev -x quickshell | wc -l; grep -a -i -E "ELTOWALL|error|Failed" /tmp/qs2.log | tail -5 | cut -c1-200'
echo "== 3 battery mock (gif)"
setwp anim.gif
$S 'sudo systemctl stop upower 2>&1 | tail -1; sudo mkdir -p /etc/dbus-1/system.d; printf "<!DOCTYPE busconfig PUBLIC \"-//freedesktop//DTD D-BUS Bus Configuration 1.0//EN\" \"http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd\"><busconfig><policy context=\"default\"><allow own=\"org.freedesktop.UPower\"/><allow send_destination=\"org.freedesktop.UPower\"/></policy></busconfig>" | sudo tee /etc/dbus-1/system.d/zz-mock-upower.conf >/dev/null; sudo systemctl reload dbus 2>&1 | tail -1; sleep 1
sudo sh -c "setsid python3 -m dbusmock --system -t upower > /tmp/mock.log 2>&1 < /dev/null &"; sleep 4; sleep 3; cat /tmp/mock.log | head -8; sudo busctl --system list 2>&1 | grep -i upower; busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>&1'
$S 'sudo pkill -u dev quickshell; sleep 2'
$S "$U sh -c 'setsid quickshell -p /opt/elto-session/panel-widgets/elto-shell.qml > /tmp/qs3.log 2>&1 < /dev/null &'"; sleep 12
$S 'busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery'
shot_n w_b1; sleep 2; shot_n w_b2
$S 'grep -a "ELTOWALL" /tmp/qs3.log | tail -4 | cut -c1-220'
echo "== set OnBattery true"
$S 'sudo busctl --system call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.DBus.Mock UpdateProperties "sa{sv}" org.freedesktop.UPower 1 OnBattery b true 2>&1; busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery'; sleep 4
shot_n w_p1; sleep 3; shot_n w_p2; sleep 2; shot_n w_p3
$S 'grep -a "ELTOWALL" /tmp/qs3.log | tail -8 | cut -c1-220'
echo "-- cpu paused"; qscpu
$S 'sudo busctl --system call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.DBus.Mock UpdateProperties "sa{sv}" org.freedesktop.UPower 1 OnBattery b false 2>&1'; sleep 4
shot_n w_r1; sleep 2; shot_n w_r2
$S 'pgrep -u dev -x quickshell | wc -l'
