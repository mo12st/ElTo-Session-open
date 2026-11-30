#!/bin/bash
# Boots the built ISO in QEMU (no ssh, no network login) and takes real screenshots over QMP.
[ -f "$(dirname "$0")/INSTALL_TEST" ] && exec bash "$(dirname "$0")/installer-test.sh" "$@"
ISO=$(ls $1/*.iso | head -1); ls -la "$ISO"
ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm; echo ACCEL=$ACCEL
echo CPU=${ELTO_CPU:-Conroe}
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu ${ELTO_CPU:-Conroe} -cdrom "$ISO" -boot d \
  -device virtio-vga -display none -serial file:/tmp/serial.log \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
shot() { rm -f "$1"; python3 - "$1" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"screendump","arguments":{"filename":sys.argv[1]}})+"\n");f.flush();print(f.readline().strip())
PY
convert "$1" /tmp/$2.png 2>&1; echo "===== BEGIN-SHOT $2 ====="; base64 -w0 /tmp/$2.png; echo; }
qkey() { python3 - "$1" <<'PY2'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"send-key","arguments":{"keys":[{"type":"qcode","data":sys.argv[1]}]}})+"\n");f.flush();print(f.readline().strip())
PY2
}
# SAFE-GRAPHICS test: select the second entry, show its kernel line with Tab (syslinux), then boot it.
sleep 2
for i in 1 2 3; do qkey shift; sleep 1; shot /tmp/s.ppm sg_m$i; done
qkey down; sleep 1; shot /tmp/s.ppm sg_sel
qkey tab; sleep 1; shot /tmp/s.ppm sg_tab
qkey esc; sleep 1; shot /tmp/s.ppm sg_esc
qkey ret
for t in 20 60 120 200; do sleep $([ $t = 20 ] && echo 20 || echo 60); shot /tmp/s.ppm sg_t$t; done
sleep 60; shot /tmp/s.ppm sg_t260
tail -150 /tmp/serial.log | cut -c1-200
