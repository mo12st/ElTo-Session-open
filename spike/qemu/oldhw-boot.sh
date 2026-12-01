#!/bin/bash
# Old-hardware profile: the built ISO (latest elto-iso-clean artifact of this repo) on a Core 2 era CPU model with 1 GiB RAM.
# This limits the instruction set and the memory, NOT the speed: timings do not match a real 2009 Core 2 Duo.
set -x
REPO=${GITHUB_REPOSITORY:?}
[ -e /dev/kvm ] || { echo "FAIL FAST: no /dev/kvm on this runner"; exit 1; }
sudo chmod 666 /dev/kvm; [ -w /dev/kvm ] || { echo "FAIL FAST: /dev/kvm not writable"; exit 1; }
CPU=""
for m in Penryn Conroe; do
  if qemu-system-x86_64 -accel kvm -cpu $m -m 64 -display none -S -daemonize -pidfile /tmp/dry.pid -qmp unix:/tmp/dry.sock,server,nowait 2>/tmp/dry.err; then
    kill $(cat /tmp/dry.pid) 2>/dev/null; sleep 1; CPU=$m; break
  fi
  echo "KVM did not accept -cpu $m: $(head -c 200 /tmp/dry.err)"
done
[ -n "$CPU" ] || { echo "FAIL FAST: KVM accepts neither Penryn nor Conroe (TCG would be far too slow for the installer test)"; exit 1; }
echo "OLDHW cpu=$CPU mem=${ELTO_MEM:-1024} smp=2 accel=kvm"
H="Authorization: Bearer $GH_TOKEN"
ID=$(curl -s -H "$H" "https://api.github.com/repos/$REPO/actions/artifacts?name=elto-iso-clean&per_page=5" | jq -r '[.artifacts[]|select(.expired==false)][0].id')
echo "artifact id $ID"; [ -n "$ID" ] && [ "$ID" != null ] || { echo "FAIL FAST: no live elto-iso-clean artifact"; exit 1; }
mkdir -p /tmp/isodl && curl -sSL -H "$H" -o /tmp/isodl/a.zip "https://api.github.com/repos/$REPO/actions/artifacts/$ID/zip" && cd /tmp/isodl && unzip -q a.zip && rm a.zip && ls -la
cd "$GITHUB_WORKSPACE"
mkdir -p /tmp/iso1 && mv /tmp/isodl/*.iso /tmp/iso1/ && ls /tmp/iso1
export ELTO_CPU=$CPU ELTO_MEM=${ELTO_MEM:-1024} ELTO_NOARG=1 LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software
bash iso-clean/installer-test.sh /tmp/iso1
