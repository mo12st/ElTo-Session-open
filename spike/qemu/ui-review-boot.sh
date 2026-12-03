#!/bin/bash
# ui-review: install the ElTo session from the dispatched ref (./pr) on a clean Arch cloud VM,
# log in over SDDM, and take a full set of interface screenshots for the interface pass:
# first-run welcome, desktop + dock, drawer, quick settings, every Control page, then the
# same again in Arabic (ar_EG). All shots go to the log as BEGIN-SHOT base64; nothing here
# gates - the human (agent) reads the shots and reports what looks off.
set -x
REPO=$PWD; cd /tmp
curl -sSL -o arch.qcow2 https://geo.mirror.pkgbuild.com/images/latest/Arch-Linux-x86_64-cloudimg.qcow2; ls -la arch.qcow2
qemu-img resize arch.qcow2 14G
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
echo "instance-id: uireview" > meta-data
cloud-localds seed.img user-data meta-data
ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm
echo "ACCEL=$ACCEL"
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu max \
  -drive file=arch.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw \
  -device virtio-vga -device qemu-xhci -device usb-tablet -display none -serial file:/tmp/serial.log \
  -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=n0 \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
START=$(date +%s)
for i in $(seq 1 90); do
  if sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -p 2222 dev@127.0.0.1 'echo SSH-UP' 2>/dev/null; then echo "booted in $(( $(date +%s) - START ))s"; break; fi
  sleep 8
done
S="timeout 200 sshpass -p devpass ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -p 2222 dev@127.0.0.1"
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
qmp() { python3 - "$@" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
for a in sys.argv[1:]:
    f.write(a+"\n");f.flush();print(f.readline().strip())
PY
}
sm() { rm -f /tmp/s.ppm; qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"/tmp/s.ppm\"}}" >/dev/null; if [ ! -s /tmp/s.ppm ]; then echo "SM-FAIL $1: screendump produced no /tmp/s.ppm"; else convert /tmp/s.ppm /tmp/$1.png; fi; echo "===== BEGIN-SHOT $1 ====="; [ -s /tmp/$1.png ] && base64 -w0 /tmp/$1.png; echo; echo "===== END-SHOT $1 ====="; }
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }

echo "== provision the session from ./pr (the dispatched ref)"
(cd $REPO/pr && tar --exclude=.git -czf /tmp/repo.tgz .) && $SC /tmp/repo.tgz dev@127.0.0.1:/tmp/ 2>&1 | tail -1
$S 'sudo pacman -Syu --noconfirm --needed sddm kwin quickshell foot qt6-wayland qt6-svg qt6-declarative mesa libglvnd ttf-dejavu noto-fonts noto-fonts-extra ttf-nunito ttf-ibm-plex make gcc pkgconf wayland plasma-wayland-protocols wayland-protocols libnotify kcalc dolphin kate gwenview okular konsole plasma-integration breeze kscreenlocker playerctl python >/tmp/pacman.log 2>&1; tail -2 /tmp/pacman.log
sudo pacman -S --noconfirm --needed plasma5support 2>&1 | tail -2
mkdir -p /tmp/repo && tar -xzf /tmp/repo.tgz -C /tmp/repo && sudo bash /tmp/repo/session/install.sh 2>&1 | tail -5
ls -la /usr/local/bin/elto-session /usr/local/bin/elto-control /usr/share/wayland-sessions/elto.desktop /opt/elto-session/session/elto-supervise /usr/local/bin/elto-windowlist
grep -n "backend" /opt/elto-session/taskbar/waybar_gen.py | head -3
sudo mkdir -p /etc/sddm.conf.d && printf "[Theme]\nCurrent=elto-qp\n" | sudo tee /etc/sddm.conf.d/elto.conf
pacman -Q ttf-ibm-plex; fc-list | grep -ci plex; fc-match IBM\ Plex\ Sans; fc-match IBM\ Plex\ Sans\ Arabic; fc-match 'sans:lang=ar'
sudo systemctl disable --now getty@tty1 2>&1 | tail -1
sudo systemctl enable sddm 2>&1 | tail -1
sudo systemctl start sddm; sleep 30; systemctl is-active sddm'
sm ui_01_greeter
$S "mkdir -p ~/.config; printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > ~/.config/kscreenlockerrc"
for k in d e v p a s s ret; do key $k; done; sleep 35
$S 'pgrep -a "kwin|quickshell" | cut -c1-100 | head -6; tail -6 ~/.local/state/elto-session.log 2>&1'
sm ui_02_welcome_first_run
echo "== fonts available to the session (review: IBM Plex? Arabic coverage?)"
$S 'fc-list | grep -i -e plex -e nunito -e arab -e noto | cut -c1-90 | head -14'
echo "== close the welcome window, plain desktop + dock"
$S "pkill -f 'welcome[.]qml'; pkill -f 'elto-control/Main[.]qml'; sleep 3"
sm ui_03_desktop
echo "== app drawer via quickshell ipc"
U='sudo -u dev HOME=/home/dev WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus'
$S "$U quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call drawer toggle 2>&1; sleep 3"
sm ui_04_drawer
$S "$U quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call drawer toggle 2>&1; sleep 2"
echo "== quick settings drawer"
$S "$U quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call quickdrawer toggle 2>&1; sleep 3"
sm ui_05_quicksettings
$S "$U quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call quickdrawer toggle 2>&1; sleep 2"
echo "== Control pages"
cat > /tmp/runctl.sh <<'EOS'
#!/bin/bash
pkill -f elto-control/Main.qml; sleep 1; rm -f /tmp/ctl.log
sudo -u dev HOME=/home/dev WAYLAND_DISPLAY=wayland-0 XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus sh -c "setsid /usr/local/bin/elto-control $1 >/tmp/ctl.log 2>&1 </dev/null &"
sleep 7
grep -i -e error -e unavailable -e "not a type" /tmp/ctl.log | cut -c1-200 | head -4
EOS
$SC /tmp/runctl.sh dev@127.0.0.1:/tmp/ >/dev/null 2>&1
for p in home system devices network personalization apps accounts language; do
  echo "== page $p"; $S "bash /tmp/runctl.sh $p"; sm ui_c_$p
done
echo "== Arabic (ar_EG): control.json is watched, applies live"
$S 'mkdir -p ~/.config/elto; printf "{\"language\":\"ar_EG\"}" > ~/.config/elto/control.json; sleep 6'
sm ui_ar_desktop
$S "bash /tmp/runctl.sh home"; sm ui_ar_home
$S "bash /tmp/runctl.sh language"; sm ui_ar_language
$S 'pkill -f elto-control/Main.qml; sleep 2'
sm ui_ar_desktop2
echo "== back to English"
$S 'printf "{\"language\":\"en\"}" > ~/.config/elto/control.json; sleep 6'
sm ui_06_back_en
echo "== worlds manager + appearance/themes pages"
$S "bash /tmp/runctl.sh worlds"; sm ui_c_worlds
$S "bash /tmp/runctl.sh appearance"; sm ui_c_appearance
$S "bash /tmp/runctl.sh themes"; sm ui_c_themes
echo "== lock screen (kscreenlocker picks org.elto.shell from plasmashellrc)"
$S "mkdir -p ~/.config && printf '[Shell]\nShellPackage=org.elto.shell\n' > ~/.config/plasmashellrc"
$S "loginctl list-sessions --no-legend; sudo loginctl lock-sessions 2>&1; sleep 8; pgrep -a kscreenlocker | cut -c1-120; tail -5 ~/.local/state/elto-session.log | cut -c1-160"
sm ui_07_lockscreen
$S "sudo loginctl unlock-sessions 2>&1; pkill -f 'kscreenlocker_greet'; sleep 3"
sm ui_08_unlocked
echo "== desktop widgets: clock, calendar, note, plugin (light), then Arabic, then the Widgets page"
$S 'mkdir -p ~/.config/elto/plugins/demo; printf "Buy milk\nCall Sara at 5" > ~/.config/elto/note.txt
printf "{\"name\":\"Demo\",\"file\":\"widget.qml\",\"height\":90}" > ~/.config/elto/plugins/demo/plugin.json
printf "import QtQuick\nItem { Text { anchors.centerIn: parent; text: \"Plugin demo\"; font.pixelSize: 18; color: \"#202522\" } }\n" > ~/.config/elto/plugins/demo/widget.qml
printf "{\"options\":{\"mode\":\"light\",\"qp\":\"on\",\"widgetClock\":\"on\",\"widgetCalendar\":\"on\",\"widgetNote\":\"on\",\"widgetPlugins\":\"on\"}}" > ~/.config/elto/theme.json; sleep 8'
sm ui_13_widgets
$S 'printf "{\"language\":\"ar_EG\"}" > ~/.config/elto/control.json; sleep 6'
sm ui_14_widgets_ar
$S 'printf "{\"language\":\"en\"}" > ~/.config/elto/control.json; sleep 4'
$S "bash /tmp/runctl.sh widgets"; sm ui_15_widgets_page
$S "pkill -f 'elto-control/Main[.]qml'; sleep 1"
echo "== dark mode (options.mode=dark in theme.json)"
$S 'mkdir -p ~/.config/elto; printf "{\"options\":{\"mode\":\"dark\",\"qp\":\"on\",\"widgetClock\":\"on\",\"widgetCalendar\":\"on\",\"widgetNote\":\"on\",\"widgetPlugins\":\"on\"}}" > ~/.config/elto/theme.json; sleep 6'
sm ui_09_dark_desktop
$S "bash /tmp/runctl.sh appearance"; sm ui_10_dark_appearance
$S "bash /tmp/runctl.sh home"; sm ui_11_dark_home
$S 'pkill -f elto-control/Main[.]qml; sleep 1'
$S "$U quickshell ipc -p /opt/elto-session/panel-widgets/elto-shell.qml call drawer toggle 2>&1; sleep 3"
sm ui_12_dark_drawer
echo "== ui-review done"
