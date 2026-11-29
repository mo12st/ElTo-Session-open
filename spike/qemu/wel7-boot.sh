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
echo "== W0 welcome first run"
sleep 25
$S 'pgrep -a quickshell | cut -c1-100; ls ~/.local/state/elto/ 2>&1; ls /opt/elto-session/welcome/app-icons | wc -l; sudo tail -5 /home/dev/.local/state/elto-session.log; pacman -Q polkit-kde-agent; pgrep -a polkit'
$S "setsid $ENVU /usr/lib/polkit-kde-authentication-agent-1 >/tmp/pka.log 2>&1 </dev/null &" ; sleep 3; $S 'pgrep -a polkit | cut -c1-100'
shot /tmp/w0.ppm wel_p0
key ret; sleep 2; shot /tmp/w1.ppm wel_p1
key ret; sleep 2; shot /tmp/w2.ppm wel_p2
key ret; sleep 4; shot /tmp/w3.ppm wel_p3_apps
# categories (window assumed centered 180,90)
for i in 1 2 3 4 5 6 7 8; do click 300 $((213+42*i)); shot /tmp/c$i.ppm wel_cat$i; done
click 300 213; sleep 1
echo "== T2 toggle"
click 552 290; shot /tmp/t2a.ppm wel_toggle_on_off
click 552 290; sleep 1
click 930 145; for k in v l c; do key $k; done; sleep 2; shot /tmp/t2b.ppm wel_search_vlc
for k in backspace backspace backspace; do key $k; done; sleep 1
echo "== T4 offline"
$S 'sudo cp /etc/pacman.d/mirrorlist /tmp/mirrorlist.bak; sudo sed -i "s/^Server/#Server/" /etc/pacman.d/mirrorlist; grep -c "^Server" /etc/pacman.d/mirrorlist'
click 960 603; sleep 4; shot /tmp/o1.ppm wel_polkit
for k in d e v p a s s ret; do key $k; done; sleep 10
shot /tmp/o2.ppm wel_offline_error
$S 'cat ~/.local/state/elto/apps-install.rc; tail -5 ~/.local/state/elto/apps-install.log'
echo "== Esc back (click window first to restore focus after the polkit dialog)"
click 640 160; key esc; sleep 2; shot /tmp/e1.ppm wel_esc_back
$S 'ls ~/.local/state/elto/'
key ret; sleep 3
echo "== T3 online install + libreoffice (fallback glyph), finish while installing"
$S 'sudo cp /tmp/mirrorlist.bak /etc/pacman.d/mirrorlist; grep -c "^Server" /etc/pacman.d/mirrorlist'
click 300 302; shot /tmp/o3.ppm wel_office
click 556 304; sleep 1; shot /tmp/o4.ppm wel_office_added
click 961 616; sleep 4; shot /tmp/i1.ppm wel_polkit2
for k in d e v p a s s ret; do key $k; done
click 996 659; sleep 1; shot /tmp/i3.ppm wel_done_bg
$S 'pgrep -a pacman | cut -c1-90'
click 640 504; sleep 3
$S 'pgrep -af welcome.qml | cut -c1-80; echo marker:; cat ~/.local/state/elto/welcome-v1.done; echo; pgrep -a pacman | cut -c1-80; cat ~/.local/state/elto/apps-install.rc 2>&1'
shot /tmp/i4.ppm wel_after_finish
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18; do R=$($S 'cat ~/.local/state/elto/apps-install.rc 2>/dev/null'); [ -n "$R" ] && break; sleep 10; done
echo "rc=$R"
$S 'tail -3 ~/.local/state/elto/apps-install.log; pacman -Q firefox thunderbird libreoffice-fresh; ls /usr/share/applications | grep -i "firefox\|thunderbird\|libreoffice-startcenter\|startcenter"'
shot /tmp/i5.ppm wel_notify_done
echo "== T5 reopen"
$S "$ENVU /opt/elto-session/welcome/elto-welcome-autostart.sh; sleep 3; pgrep -af welcome.qml | cut -c1-80; echo autostart-after-marker-done"
$S "setsid $ENVU quickshell -p /opt/elto-session/welcome/welcome.qml >/tmp/wq.log 2>&1 </dev/null &"; sleep 8
click 640 160; key ret; key ret; key ret; sleep 4; shot /tmp/r1.ppm wel_reopen_installed
click 300 226; sleep 2; shot /tmp/r2.ppm wel_reopen_comm
$S 'tail -3 /tmp/wq.log'
echo done
