#!/bin/bash
# Installer test (QEMU, BIOS): boot the ISO with a blank disk, start the installer (kernel arg elto.installer=1 console=ttyS0,115200 typed in the syslinux menu),
# click through the pages with real screenshots, then reboot from the disk alone and screenshot the installed system.
ISO=$(ls $1/*.iso | head -1); ls -la "$ISO"
ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm; echo ACCEL=$ACCEL
qemu-img create -f qcow2 /tmp/disk.qcow2 20G
Q() { python3 - "$@" <<'PY'
import socket,json,sys,time
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
def cmd(c,a=None):
    f.write(json.dumps({"execute":c,"arguments":a or {}})+"\n");f.flush()
    while True:
        r=f.readline()
        if '"return"' in r or '"error"' in r: return r
m=sys.argv[1]
if m=='key': cmd("send-key",{"keys":[{"type":"qcode","data":k} for k in sys.argv[2:]]})
elif m=='click':
    x,y=int(sys.argv[2]),int(sys.argv[3])
    ev=lambda b,d:[{"type":"abs","data":{"axis":"x","value":x*32767//1279}},{"type":"abs","data":{"axis":"y","value":y*32767//799}}]
    cmd("input-send-event",{"events":ev(0,0)}); time.sleep(0.3)
    cmd("input-send-event",{"events":[{"type":"btn","data":{"button":"left","down":True}}]}); time.sleep(0.15)
    cmd("input-send-event",{"events":[{"type":"btn","data":{"button":"left","down":False}}]})
elif m=='shot': cmd("screendump",{"filename":sys.argv[2]})
PY
}
shot() { rm -f /tmp/s.ppm; Q shot /tmp/s.ppm; convert /tmp/s.ppm /tmp/$1.png 2>&1; echo "===== BEGIN-SHOT $1 ====="; base64 -w0 /tmp/$1.png; echo; }
typ() { local i c; for ((i=0;i<${#1};i++)); do c=${1:i:1}; case $c in [A-Z]) Q key shift $(echo $c|tr A-Z a-z);; .) Q key dot;; =) Q key equal;; -) Q key minus;; " ") Q key spc;; @) Q key shift 2;; /) Q key slash;; ";") Q key semicolon;; "'") Q key apostrophe;; :) Q key shift semicolon;; _) Q key shift minus;; ">") Q key shift dot;; "|") Q key shift backslash;; "*") Q key shift 8;; '$') Q key shift 4;; *) Q key $c;; esac; sleep 0.15; done; }
echo "== PHASE 1: installer"
FW=()
if [ -n "${ELTO_UEFI:-}" ]; then
  OVMF_CODE=$(ls /usr/share/OVMF/OVMF_CODE*.fd /usr/share/ovmf/OVMF_CODE*.fd 2>/dev/null | head -1)
  OVMF_VARS=$(ls /usr/share/OVMF/OVMF_VARS*.fd /usr/share/ovmf/OVMF_VARS*.fd 2>/dev/null | head -1)
  cp "$OVMF_VARS" /tmp/vars.fd
  FW=(-drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" -drive if=pflash,format=raw,file=/tmp/vars.fd)
  echo "UEFI firmware: $OVMF_CODE"
fi
qemu-system-x86_64 -accel $ACCEL -m ${ELTO_MEM:-4096} -smp 2 -cpu ${ELTO_CPU:-Conroe} "${FW[@]}" -cdrom "$ISO" -drive file=/tmp/disk.qcow2,if=virtio -boot d \
  -device virtio-vga -device qemu-xhci -device usb-tablet -display none -serial file:/tmp/serial.log \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
sleep 4
if [ -n "${ELTO_UEFI:-}" ]; then
  # grub menu: e to edit, down to the linux line, End, append the args, Ctrl-x to boot
  sleep 4; shot uefi_menu
  Q key e; sleep 2; shot uefi_edit
  Q key down; Q key down; Q key end; sleep 1
  typ " elto.installer=1 console=ttyS0,115200"; shot uefi_cmdline
  Q key ctrl x
elif [ -n "${ELTO_NOARG:-}" ]; then shot inst_cmdline; Q key ret; else Q key tab; sleep 1; typ " elto.installer=1 console=ttyS0,115200"; shot inst_cmdline; Q key ret; fi
sleep 150; shot inst_a0
for n in 1 2 3 4; do Q key alt n; sleep 4; shot inst_p$n; done
# Users page: name, (login follows the name), computer name, password twice
typ "ElTo Tester"; Q key tab; sleep 1; Q key tab; typ "elto"; Q key tab; typ "elto1234"; Q key tab; typ "elto1234"; sleep 2; shot inst_users
Q key alt n; sleep 4; shot inst_summary
Q key alt i; sleep 3; shot inst_confirm
Q key alt i; sleep 3; shot inst_go
for i in 1 2 3 4 5 6 7 8 9 10; do sleep 60; shot inst_w$i; done
grep -a -A70 "Starting job \"unpackfs\"" /tmp/serial.log | grep -av "^ *\.\. Running QList(\"rsync" | cut -c1-240 | head -110
echo "== PHASE 2: boot the installed disk alone"
Q key alt n 2>/dev/null; sleep 1
python3 - <<'PY2'
import socket,json
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"quit"})+"\n");f.flush()
PY2
sleep 3
qemu-system-x86_64 -accel $ACCEL -m ${ELTO_MEM:-4096} -smp 2 -cpu ${ELTO_CPU:-Conroe} "${FW[@]}" -drive file=/tmp/disk.qcow2,if=virtio -boot c \
  -device virtio-vga -device qemu-xhci -device usb-tablet -display none -serial file:/tmp/serial2.log \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
for t in 20 40 60 90; do sleep $t; shot disk_t$t; done
typ "elto1234"; Q key ret; sleep 60; shot disk_login1; sleep 60; shot disk_login2
tail -30 /tmp/serial2.log | cut -c1-160

if [ -n "${ELTO_ROLLBACK:-}" ]; then
echo "== PHASE 2b: btrfs rollback on the installed @ layout (tty2, blind typing)"
# the desktop session is logged in; switch to tty2 and use the console
Q key ctrl alt f2; sleep 6; shot rb_tty
typ "elto"; Q key ret; sleep 3
typ "elto1234"; Q key ret; sleep 4; shot rb_login
typ "echo RB-CHECK; swapon --show; zramctl; mount | grep -E 'btrfs|subvol' | head -6"; Q key ret; sleep 5; shot rb_zram
typ "sudo elto-snapshots create rollback-test"; Q key ret; sleep 3
typ "elto1234"; Q key ret; sleep 8; shot rb_create
typ "sudo touch /etc/zmark-rb"; Q key ret; sleep 3
typ "sudo elto-snapshots rollback 1 --yes"; Q key ret; sleep 10; shot rb_rollback
typ "sudo reboot"; Q key ret; sleep 5
# after reboot: tty2 again, the marker must be gone and a @pre-rollback snapshot must exist
sleep 75; shot rb_boot2
Q key ctrl alt f2; sleep 6
typ "elto"; Q key ret; sleep 3
typ "elto1234"; Q key ret; sleep 4
typ "echo RB-RESULT; ls /etc/zmark-rb; ls /.snapshots 2>/dev/null | head; sudo elto-snapshots list"; Q key ret; sleep 6; shot rb_result
Q key ctrl alt f1; sleep 4
fi

echo "== PHASE 3: files of the installed disk (live leftovers must be gone)"
Q quit 2>/dev/null; python3 - <<'PY3'
import socket,json
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"quit"})+"\n");f.flush()
PY3
sleep 4
pkill -x qemu-system-x86 2>/dev/null || pkill -f qemu-system-x86_64 2>/dev/null; sleep 5
qemu-img convert -O raw /tmp/disk.qcow2 /tmp/disk.raw
sudo mkdir -p /mnt/inst
LO=$(sudo losetup -fP --show /tmp/disk.raw); sudo partprobe $LO 2>/dev/null; sleep 2; sudo fdisk -l /tmp/disk.raw | tail -6 | sed 's/^/CHECK part: /'
ROOTP=$(lsblk -lnpo NAME,SIZE,FSTYPE $LO | awk '$3=="ext4"||$3=="btrfs"||$3=="xfs"{print $1}' | tail -1); echo "CHECK root partition: $ROOTP"
sudo mount -o ro $ROOTP /mnt/inst && {
  M=/mnt/inst
  echo "CHECK polkit rules dir:"; ls $M/etc/polkit-1/rules.d 2>&1 | sed 's/^/  /'
  for f in etc/polkit-1/rules.d/49-elto-installer.rules usr/local/bin/elto-install usr/local/libexec/elto-install-root etc/sddm.conf.d/zz-live.conf etc/motd etc/mkinitcpio.conf.d/archiso.conf; do
    if [ -e $M/$f ]; then echo "CHECK $f: PRESENT"; else echo "CHECK $f: absent"; fi
  done
  echo "CHECK sddm autologin settings:"; sudo grep -rn -i "autologin\|^User=" $M/etc/sddm.conf $M/etc/sddm.conf.d 2>&1 | sed 's/^/  /'
  echo "CHECK users with uid>=1000:"; awk -F: '$3>=1000 && $3<60000 {print "  " $1 " uid=" $3}' $M/etc/passwd
  echo "CHECK root password field:"; sudo awk -F: '$1=="root"{print "  " substr($2,1,2)}' $M/etc/shadow
  sudo umount $M
} || echo "CHECK could not mount the installed disk"
