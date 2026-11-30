#!/bin/bash
# Installer test (QEMU, BIOS): boot the ISO with a blank disk, start the installer (kernel arg elto.installer=1 typed in the syslinux menu),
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
typ() { local i c; for ((i=0;i<${#1};i++)); do c=${1:i:1}; case $c in [A-Z]) Q key shift $(echo $c|tr A-Z a-z);; .) Q key dot;; =) Q key equal;; -) Q key minus;; " ") Q key spc;; @) Q key shift 2;; *) Q key $c;; esac; sleep 0.15; done; }
echo "== PHASE 1: installer"
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu ${ELTO_CPU:-Conroe} -cdrom "$ISO" -drive file=/tmp/disk.qcow2,if=virtio -boot d \
  -device virtio-vga -device qemu-xhci -device usb-tablet -display none -serial file:/tmp/serial.log \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
sleep 4; Q key tab; sleep 1; typ " elto.installer=1"; shot inst_cmdline; Q key ret
sleep 150; shot inst_a0
for n in 1 2 3 4 5 6; do Q key alt n; sleep 4; shot inst_p$n; done
tail -40 /tmp/serial.log | cut -c1-200
