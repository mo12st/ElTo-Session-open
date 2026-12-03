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
PNGZ() { stat -c %s /tmp/$1.png 2>/dev/null || echo 0; }
gui_gate() { # name min-bytes - fail the job when an expected graphical screen is not there
  local z; z=$(PNGZ $1); echo "GATE $1: $z bytes (need >= $2)"
  [ "$z" -ge "$2" ] || { echo "FAIL: $1 does not show the expected graphical screen ($z bytes)"; exit 1; }; }
text_ok() { # name - 0 when the shot looks like a text console. PNG byte size cannot tell a flat
  # GUI screen from text (a light flat desktop compresses small), so judge by brightness:
  # a getty is nearly black with a few text lines (tiny mean, real variance); the ElTo GUI is
  # bright; a dead screen is pure black (sd ~ 0). A getty's mean can be as low as 0.0006 -
  # the 0.01 lower bound from the first version rejected real gettys. The boot splash also
  # passes these thresholds; the gate_changed liveness checks after login are what catch it.
  local mean sd
  read mean sd < <(convert /tmp/$1.png -colorspace Gray -format "%[fx:mean] %[fx:standard_deviation]" info:)
  echo "GATE $1: mean=$mean sd=$sd (text console: mean < 0.5, sd > 0.005)"
  python3 -c "import sys; m=float('$mean'); s=float('$sd'); sys.exit(0 if (m < 0.5 and s > 0.005) else 1)"
}
text_gate() { text_ok "$@" || { echo "FAIL: $1 is not a text console"; exit 1; }; }
stop_qemu() {
  python3 - <<'PYQ' 2>/dev/null || true
import socket,json
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"quit"})+"\n");f.flush()
PYQ
  sleep 3; pkill -x qemu-system-x86_64 2>/dev/null; sleep 4
}
host_force_text_mode() { # force multi-user.target on the installed disk via a systemd default.target
  # override. This replaces the old grub.cfg edit: which file GRUB reads depends on its baked prefix
  # (and can change after a rollback switches the default subvolume), while /etc/systemd/system/
  # default.target wins no matter how the kernel was booted. The override lives in @, so a snapshot
  # taken after this point keeps it; the readback below makes a failed edit fail the job loudly.
  # one disk file from the first host edit on: the raw is booted and re-edited, never the qcow2
  # again - re-converting would drop every in-VM change (snapshots, markers, evidence files).
  [ -f /tmp/disk.raw ] || qemu-img convert -O raw /tmp/disk.qcow2 /tmp/disk.raw
  sudo mkdir -p /mnt/inst
  local LO ROOTP E T
  LO=$(sudo losetup -fP --show /tmp/disk.raw); sleep 2
  ROOTP=$(lsblk -lnpo NAME,FSTYPE $LO | awk '$2=="btrfs"{print $1}' | tail -1); echo "console-boot: btrfs partition $ROOTP"
  sudo mount "$ROOTP" /mnt/inst || { echo "FAIL: could not mount the installed disk for text-mode edit"; exit 1; }
  E=/mnt/inst/@/etc/systemd/system
  sudo test -d /mnt/inst/@/etc || E=/mnt/inst/etc/systemd/system
  sudo mkdir -p "$E"
  sudo ln -sf /usr/lib/systemd/system/multi-user.target "$E/default.target"
  T=$(sudo readlink "$E/default.target" || true)
  echo "console-boot: default.target -> $T"
  [ "$T" = "/usr/lib/systemd/system/multi-user.target" ] || { echo "FAIL: text-mode override did not land"; sudo umount /mnt/inst; sudo losetup -d "$LO"; exit 1; }
  sudo umount /mnt/inst; sudo losetup -d "$LO"
}
boot_disk_text() { # shot-name - boot the edited disk, expect a getty; slow boot gets one more window,
  # and the login attempt after this runs either way so a dead console still leaves evidence
  qemu-system-x86_64 -accel $ACCEL -m ${ELTO_MEM:-4096} -smp 2 -cpu ${ELTO_CPU:-Conroe} "${FW[@]}" -drive file=/tmp/disk.raw,if=virtio,format=raw -boot c \
    -device virtio-vga -device qemu-xhci -device usb-tablet -display none -serial file:/tmp/serial3.log \
    -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
  sleep 75; shot $1
  # in multi-user mode getty@tty1 comes up on tty1 itself - do NOT VT-switch away from it
  # (an earlier version switched to tty2, which is a black VT with no getty here).
  text_ok $1 && return 0
  echo "console-boot: $1 not a text console at 75s; serial tail:"
  tail -30 /tmp/serial3.log 2>/dev/null | cut -c1-160
  Q key ret; sleep 45; shot ${1}_late
  text_ok ${1}_late || echo "console-boot: still not text at ${1}_late; continuing to the login attempt for evidence"
}

gate_changed() { # older newer - fail when typing changed nothing on screen (we are not at a shell)
  local d
  d=$(convert /tmp/$1.png /tmp/$2.png -compose difference -composite -format "%[fx:mean]" info: 2>/dev/null || echo 0)
  echo "GATE change $1 -> $2: diff=$d (need > 0.0003)"
  # a successful getty login only adds a few short text lines (diff ~0.00047); a dead
  # console or a stuck splash changes nothing (~1e-6). The old 0.0005 rejected real logins.
  python3 -c "import sys; sys.exit(0 if float('$d') > 0.0003 else 1)" \
    || { echo "FAIL: screen did not change from $1 to $2 - keystrokes went nowhere"; exit 1; }
}
tty_login() { # shot-name previous-shot - log in on the getty as the installer-created user;
  # the screen must change twice: at the login echo and at the shell prompt
  typ "elto"; Q key ret; sleep 3
  typ "elto1234"; Q key ret; sleep 6; shot $1
  text_gate $1
  [ -n "$2" ] && gate_changed $2 $1
}
typ() { local i c; for ((i=0;i<${#1};i++)); do c=${1:i:1}; case $c in [A-Z]) Q key shift $(echo $c|tr A-Z a-z);; .) Q key dot;; =) Q key equal;; -) Q key minus;; " ") Q key spc;; @) Q key shift 2;; /) Q key slash;; ";") Q key semicolon;; "'") Q key apostrophe;; :) Q key shift semicolon;; _) Q key shift minus;; ">") Q key shift dot;; "|") Q key shift backslash;; "*") Q key shift 8;; '$') Q key shift 4;; ,) Q key comma;; "<") Q key shift comma;; "?") Q key shift slash;; "!") Q key shift 1;; "+") Q key equal;; "&") Q key shift 7;; *) Q key $c;; esac; sleep 0.15; done; }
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
  # systemd-boot menu (archiso boots UEFI via systemd-boot, not grub): e opens the single
  # options line in place, typing appends, Enter boots the edited entry. Ctrl-x/F10 are grub
  # keys and do nothing here.
  sleep 4; shot uefi_menu
  Q key e; sleep 2; shot uefi_edit
  Q key end; sleep 1
  typ " elto.installer=1 console=ttyS0,115200"; shot uefi_cmdline
  booted=""
  for t in 1 2 3; do
    Q key ret
    sleep 20; shot uefi_boot$t
    D=$(convert /tmp/uefi_cmdline.png /tmp/uefi_boot$t.png -compose difference -composite -format "%[fx:mean]" info: 2>/dev/null || echo 1)
    echo "UEFI boot try $t: screen diff vs editor = $D"
    python3 -c "import sys; sys.exit(0 if float('$D') > 0.002 else 1)" && { booted=1; break; }
    echo "screen unchanged, pressing Enter again"
  done
  [ -n "$booted" ] || { echo "FAIL: could not leave the UEFI systemd-boot editor"; exit 1; }
  # the typed cmdline gives the kernel console=ttyS0 only, so the screen can stay black until
  # the graphical installer comes up; the inst_a0 GUI gate below is the real boot proof.
elif [ -n "${ELTO_NOARG:-}" ]; then shot inst_cmdline; Q key ret; else Q key tab; sleep 1; typ " elto.installer=1 console=ttyS0,115200"; shot inst_cmdline; Q key ret; fi
sleep 150; shot inst_a0
gui_gate inst_a0 60000
for n in 1 2 3 4; do Q key alt n; sleep 4; shot inst_p$n; done
# Users page: name, (login follows the name), computer name, password twice
# The login field auto-fills from the full name ("ElTo Tester" -> "eltot"), and every later
  # phase logs in as "elto" - select-all + retype so the login is exactly what the phases use.
  typ "ElTo Tester"; Q key tab; Q key ctrl a; typ "elto"; Q key tab; Q key ctrl a; typ "elto"; Q key tab; typ "elto1234"; Q key tab; typ "elto1234"; sleep 2; shot inst_users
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
gui_gate disk_login2 60000

if [ -n "${ELTO_ROLLBACK:-}" ]; then
echo "== PHASE 2b: btrfs rollback on the installed @ layout (text console)"
# The desktop session is Wayland/Quickshell and does not VT-switch on Ctrl+Alt+F2 (seen in the
# previous run: rb_tty still showed the desktop). Instead of blind VT keys, boot the same disk
# into multi-user.target via a host-side grub.cfg edit, run the rollback on a real getty, and
# verify the rolled-back system the same way. Evidence files land in @home (excluded from
# rollback, so they survive it) and are asserted host-side in PHASE 3.
stop_qemu
host_force_text_mode
boot_disk_text rb_boot
tty_login rb_login rb_boot
# prime sudo once per boot before ANY sudo command. An unprimed sudo prints its lecture and
# a password prompt that swallows the next typed lines - in run 47046456889 that ate the
# snapshot create, so the rollback then failed with "snapshot 1 does not exist".
typ "sudo true"; Q key ret; sleep 2; typ "elto1234"; Q key ret; sleep 4
typ "echo RB-CHECK; swapon --show; zramctl; mount | grep btrfs | head -4"; Q key ret; sleep 5; shot rb_zram
text_gate rb_zram
gate_changed rb_login rb_zram
typ "sudo btrfs subvolume get-default / > /home/elto/rb-default-before.txt 2>&1"; Q key ret; sleep 2
typ "sudo elto-snapshots create rollback-test"; Q key ret; sleep 10; shot rb_create
typ "sudo touch /etc/zmark-rb"; Q key ret; sleep 2
typ "sudo elto-snapshots rollback 1 --yes"; Q key ret; sleep 12; shot rb_rollback
typ "sudo btrfs subvolume get-default / > /home/elto/rb-default-after.txt 2>&1"; Q key ret; sleep 2
typ "sudo reboot"; Q key ret; sleep 5
# after the rollback reboot the default subvolume may have switched; the text-mode override lives
# in @, so re-apply it to whatever is default now, then boot into the rolled-back system.
sleep 90; shot rb_boot2; stop_qemu
host_force_text_mode
boot_disk_text rb_boot3
tty_login rb_login2 rb_boot3
typ "sudo true"; Q key ret; sleep 2; typ "elto1234"; Q key ret; sleep 4
typ "echo RB-RESULT; ls /etc/zmark-rb; sudo elto-snapshots list | head -14"; Q key ret; sleep 6; shot rb_result
text_gate rb_result
gate_changed rb_login2 rb_result
typ "echo RB-RESULT > /home/elto/rb-result.txt"; Q key ret; sleep 1
typ "ls /etc/zmark-rb >> /home/elto/rb-result.txt 2>&1"; Q key ret; sleep 1
typ "sudo elto-snapshots list >> /home/elto/rb-result.txt 2>&1"; Q key ret; sleep 3
typ "sync"; Q key ret; sleep 2; shot rb_files
fi

if [ -n "${ELTO_ZRAM:-}" ]; then
echo "== PHASE 2c: zram on the installed low-RAM system (text console)"
stop_qemu
host_force_text_mode
boot_disk_text lr_boot
tty_login lr_login lr_boot
typ "echo ZRAM-CHECK; zramctl; swapon --show; free -m | head -3"; Q key ret; sleep 5; shot lr_zram
text_gate lr_zram
gate_changed lr_login lr_zram
# evidence file in @home (asserted host-side in PHASE 3c): it can only exist when the
# login and the shell really worked - a screen full of text is not proof of either.
typ "findmnt -no SOURCE /home > /home/elto/lr-zram.txt 2>&1"; Q key ret; sleep 1
typ "zramctl >> /home/elto/lr-zram.txt 2>&1"; Q key ret; sleep 1
typ "swapon --show >> /home/elto/lr-zram.txt 2>&1"; Q key ret; sleep 1
typ "echo ZRAM-RESULT >> /home/elto/lr-zram.txt"; Q key ret; sleep 1
typ "sync"; Q key ret; sleep 2; shot lr_files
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
[ -f /tmp/disk.raw ] || qemu-img convert -O raw /tmp/disk.qcow2 /tmp/disk.raw
sudo mkdir -p /mnt/inst
LO=$(sudo losetup -fP --show /tmp/disk.raw); sudo partprobe $LO 2>/dev/null; sleep 2; sudo fdisk -l /tmp/disk.raw | tail -6 | sed 's/^/CHECK part: /'
ROOTP=$(lsblk -lnpo NAME,SIZE,FSTYPE $LO | awk '$3=="ext4"||$3=="btrfs"||$3=="xfs"{print $1}' | tail -1); echo "CHECK root partition: $ROOTP"
sudo mount -o ro,subvol=@ $ROOTP /mnt/inst && {
  M=/mnt/inst
  echo "CHECK polkit rules dir:"; sudo ls $M/etc/polkit-1/rules.d 2>&1 | sed 's/^/  /'
  for f in etc/polkit-1/rules.d/49-elto-installer.rules usr/local/bin/elto-install usr/local/libexec/elto-install-root etc/sddm.conf.d/zz-live.conf etc/motd etc/mkinitcpio.conf.d/archiso.conf; do
    if sudo test -e $M/$f; then echo "CHECK $f: PRESENT"; else echo "CHECK $f: absent"; fi
  done
  echo "CHECK sddm autologin settings:"; sudo grep -rn -i "autologin\|^User=" $M/etc/sddm.conf $M/etc/sddm.conf.d 2>&1 | sed 's/^/  /'
  echo "CHECK users with uid>=1000:"; awk -F: '$3>=1000 && $3<60000 {print "  " $1 " uid=" $3}' $M/etc/passwd
  echo "CHECK root password field:"; sudo awk -F: '$1=="root"{print "  " substr($2,1,2)}' $M/etc/shadow
  sudo umount $M
} || { echo "FAIL could not mount the installed disk"; exit 1; }

if [ -n "${ELTO_ROLLBACK:-}" ]; then
  echo "== PHASE 3b: host-side rollback assertions (evidence files in @home, excluded from rollback)"
  sudo mount -o ro,subvol=@home "$ROOTP" /mnt/inst && {
    EVDIR=elto
    if ! sudo test -f /mnt/inst/elto/rb-result.txt; then
      sudo umount /mnt/inst
      sudo mount -o ro,subvol=@ "$ROOTP" /mnt/inst && EVDIR=home/elto
      echo "CHECK: evidence not in @home, trying @/home (EVDIR=$EVDIR)"
    fi
    for f in rb-result.txt rb-default-before.txt rb-default-after.txt; do
      echo "CHECK $EVDIR/$f:"; sudo cat /mnt/inst/$EVDIR/$f 2>&1 | sed 's/^/  /'
    done
    sudo grep -q "RB-RESULT" /mnt/inst/$EVDIR/rb-result.txt || { echo "FAIL: rb-result.txt missing RB-RESULT (post-rollback check never ran)"; sudo umount /mnt/inst; exit 1; }
    if sudo grep -q "No such file or directory" /mnt/inst/$EVDIR/rb-result.txt; then
      echo "CHECK rollback: /etc/zmark-rb is GONE in the rolled-back system (expected)"
    else
      echo "FAIL: /etc/zmark-rb still present after rollback (or rb-result.txt never saw the check)"; sudo umount /mnt/inst; exit 1
    fi
    sudo umount /mnt/inst
  } || { echo "FAIL could not mount the disk for rollback assertions"; exit 1; }
fi

if [ -n "${ELTO_ZRAM:-}" ]; then
  echo "== PHASE 3c: host-side zram assertions (evidence file in @home)"
  sudo mount -o ro,subvol=@home "$ROOTP" /mnt/inst && {
    EVDIR=elto
    if ! sudo test -f /mnt/inst/elto/lr-zram.txt; then
      sudo umount /mnt/inst
      sudo mount -o ro,subvol=@ "$ROOTP" /mnt/inst && EVDIR=home/elto
      echo "CHECK: evidence not in @home, trying @/home (EVDIR=$EVDIR)"
    fi
    echo "CHECK $EVDIR/lr-zram.txt:"; sudo cat /mnt/inst/$EVDIR/lr-zram.txt 2>&1 | sed 's/^/  /'
    sudo grep -q "ZRAM-RESULT" /mnt/inst/$EVDIR/lr-zram.txt || { echo "FAIL: lr-zram.txt missing ZRAM-RESULT (zram check never ran - login or shell failed)"; sudo umount /mnt/inst; exit 1; }
    sudo grep -q "/dev/zram" /mnt/inst/$EVDIR/lr-zram.txt || { echo "FAIL: no /dev/zram swap device in swapon output (zram not active on the low-RAM install)"; sudo umount /mnt/inst; exit 1; }
    sudo umount /mnt/inst
  } || { echo "FAIL could not mount the disk for zram assertions"; exit 1; }
fi
