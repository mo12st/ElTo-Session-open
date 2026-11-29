#!/bin/bash
# Boots the built ISO in QEMU (no ssh, no network login) and takes real screenshots over QMP.
ISO=$(ls $1/*.iso | head -1); ls -la "$ISO"
ACCEL=tcg; [ -w /dev/kvm ] && ACCEL=kvm; echo ACCEL=$ACCEL
echo CPU=${ELTO_CPU:-Penryn}
qemu-system-x86_64 -accel $ACCEL -m 4096 -smp 2 -cpu ${ELTO_CPU:-Penryn} -cdrom "$ISO" -boot d \
  -device virtio-vga -display none -serial file:/tmp/serial.log \
  -qmp unix:/tmp/qmp.sock,server,nowait -daemonize
shot() { rm -f "$1"; python3 - "$1" <<'PY'
import socket,json,sys
s=socket.socket(socket.AF_UNIX);s.connect('/tmp/qmp.sock');f=s.makefile('rw')
f.readline();f.write(json.dumps({"execute":"qmp_capabilities"})+"\n");f.flush();f.readline()
f.write(json.dumps({"execute":"screendump","arguments":{"filename":sys.argv[1]}})+"\n");f.flush();print(f.readline().strip())
PY
convert "$1" /tmp/$2.png 2>&1; echo "===== BEGIN-SHOT $2 ====="; base64 -w0 /tmp/$2.png; echo; }
for t in 20 60 120 200; do sleep $([ $t = 20 ] && echo 20 || echo 60); shot /tmp/s.ppm iso_t$t; done
sleep 120; shot /tmp/s.ppm iso_t380
tail -150 /tmp/serial.log | cut -c1-200
