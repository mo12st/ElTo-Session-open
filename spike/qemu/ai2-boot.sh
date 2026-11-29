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
qemu-img create -f qcow2 /tmp/target.qcow2 16G; truncate -s 256M /tmp/usb.img; mkfs.ext4 -q -L Backup /tmp/usb.img; ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm
echo "ACCEL=$ACCEL"
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu max \
  -drive file=arch.qcow2,if=virtio -drive file=seed.img,if=virtio,format=raw -drive file=/tmp/target.qcow2,if=virtio,format=qcow2 \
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
SC="sshpass -p devpass scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -P 2222"
echo "== I0 prepare (PR 121 files from branch elto-installer, test-only disk/creds/ssh additions)"
(cd $REPO/pr && ls elto-installer; cat elto-installer/elto.json | head -3)
$SC $REPO/pr/elto-installer/elto.json dev@127.0.0.1:/tmp/elto.json
cat > /tmp/mkcfg.py <<'PY'
import json,subprocess,sys
c=json.load(open('/tmp/elto.json'))
mode=sys.argv[1]
def sz(u,v): return {"sector_size":{"unit":"B","value":512},"unit":u,"value":v}
def part(fs,mp,start,size,flags,i): return {"btrfs":[],"dev_path":None,"flags":flags,"fs_type":fs,"size":sz(*size),"mount_options":[],"mountpoint":mp,"obj_id":"00000000-0000-4000-8000-00000000000%d"%i,"start":sz(*start),"status":"create","type":"primary"}
if mode=="A":
    parts=[part(None,None,("MiB",1),("MiB",1),["bios_grub"],1), part("ext4","/",("MiB",2),("GiB",14),[],2)]
else:
    parts=[part("ext4","/boot",("MiB",1),("MiB",512),["boot"],1), part("ext4","/",("MiB",513),("GiB",14),[],2)]
c["disk_config"]={"config_type":"default_layout","device_modifications":[{"device":"/dev/vdb","wipe":True,"partitions":parts}]}
c["packages"]=c["packages"]+["openssh"]
c["services"]=["sshd"]
json.dump(c,open('/tmp/test-config.json','w'),indent=1)
h=subprocess.check_output(["openssl","passwd","-6","devpass"]).decode().strip()
json.dump({"users":[{"sudo":True,"username":"dev","enc_password":h}],"root_enc_password":h},open('/tmp/test-creds.json','w'))
PY
$SC /tmp/mkcfg.py dev@127.0.0.1:/tmp/mkcfg.py
cat > /tmp/runai.sh <<'SH'
#!/bin/bash
# try partition layout A then B; first that finishes archinstall wins
sudo pacman -Sy --noconfirm archinstall 2>&1 | tail -1
for m in A B; do
  python3 /tmp/mkcfg.py $m
  echo "== attempt $m"; date
  sudo archinstall --config /tmp/test-config.json --creds /tmp/test-creds.json --silent --skip-ntp --skip-wkd --skip-version-check --skip-wifi-check > /tmp/ai-$m.log 2>&1
  rc=$?; echo "attempt $m rc=$rc"; date
  [ $rc -eq 0 ] && { echo OK-$m > /tmp/ai.done; exit 0; }
  tail -25 /tmp/ai-$m.log
  sudo umount -R /mnt 2>/dev/null; sudo wipefs -a /dev/vdb >/dev/null 2>&1
done
echo FAIL > /tmp/ai.done
SH
$SC /tmp/runai.sh dev@127.0.0.1:/tmp/runai.sh
$S 'rm -f /tmp/ai.done; setsid nohup bash /tmp/runai.sh > /tmp/runai.log 2>&1 < /dev/null &'
echo "== I1 wait for archinstall"
for i in $(seq 1 150); do
  sleep 10
  D=$($S 'cat /tmp/ai.done 2>/dev/null' 2>/dev/null)
  [ -n "$D" ] && break
  [ $((i%12)) -eq 0 ] && $S 'tail -2 /tmp/ai-A.log /tmp/ai-B.log 2>/dev/null | cut -c1-160; df -h /mnt 2>/dev/null | tail -1' 2>/dev/null
done
echo "result: $D"
$S 'cat /tmp/runai.log | cut -c1-200 | tail -60'
$S 'for f in /tmp/ai-A.log /tmp/ai-B.log; do [ -f $f ] && { echo "== $f"; grep -aiE "error|fail|exception|traceback" $f | tail -8 | cut -c1-220; }; done; ls /var/log/archinstall; sudo tail -30 /var/log/archinstall/install.log | cut -c1-200'
$S 'lsblk; sudo ls /mnt/etc | head -3; sudo cat /mnt/etc/hostname /mnt/etc/os-release 2>&1 | head -5; sudo grep -c . /mnt/var/log/pacman.log; sudo ls /mnt/opt/elto-session 2>&1 | head; sudo arch-chroot /mnt systemctl is-enabled sddm NetworkManager bluetooth sshd 2>&1; sudo ls /mnt/boot /mnt/boot/grub 2>&1 | head -12'
echo "== I2 reboot into installed disk only"
$S 'sudo sync; sudo umount -R /mnt 2>&1; sudo systemctl poweroff' 2>&1 | tail -1
for i in $(seq 1 30); do pgrep qemu-system >/dev/null || break; sleep 2; done
pgrep qemu-system && pkill qemu-system; sleep 2
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu max -drive file=/tmp/target.qcow2,if=virtio,format=qcow2 -device virtio-vga -display none -serial file:/tmp/serial2.log \
  -netdev user,id=n0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=n0 -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
sleep 40; shot /tmp/b1.ppm inst_boot
for i in $(seq 1 40); do if $S 'echo SSH-UP' 2>/dev/null; then break; fi; sleep 8; done
sleep 10
shot /tmp/b2.ppm inst_greeter
$S 'cat /etc/os-release | head -4; hostname; uname -r; systemctl is-active sddm NetworkManager sshd; systemctl is-enabled bluetooth; lsblk | head; ls /opt/elto-session | head -20; ls /usr/share/wayland-sessions; ls -la /usr/local/bin/elto-session /usr/local/bin/elto-windowlist /usr/share/plymouth/themes/elto 2>&1 | head -8; cat /etc/sddm.conf.d/elto.conf 2>&1 | head -5; ip -br a | head -3; pacman -Q linux grub waybar plymouth | head; id dev'
key() { qmp "{\"execute\":\"send-key\",\"arguments\":{\"keys\":[{\"type\":\"qcode\",\"data\":\"$1\"}]}}" >/dev/null; sleep 0.4; }
for k in backspace backspace backspace backspace backspace backspace d e v p a s s ret; do key $k; done
sleep 25
shot /tmp/b3.ppm inst_session
$S 'pgrep -a "kwin|quickshell|waybar" | cut -c1-110; tail -8 ~/.local/state/elto-session.log 2>&1 | cut -c1-200; sudo grep -i "elto\|error" /var/log/sddm.log 2>/dev/null | tail -5'
echo done
