#!/bin/bash
# L1 test: fake /proc and /sys trees. Not a hardware or VM test.
set -e
H=$(cd "$(dirname "$0")/.." && pwd)/elto-hwprobe
mk(){ t=$(mktemp -d); mkdir -p $t/proc $t/sys/block/sda/queue $t/sys/class/drm/card0/device
 printf 'MemTotal: %s kB\n' "$1" > $t/proc/meminfo
 for i in $(seq 1 $2); do printf 'processor : %s\nmodel name : %s\n' $((i-1)) "$6"; done > $t/proc/cpuinfo
 echo "$3" > $t/sys/block/sda/queue/rotational; echo 0 > $t/sys/block/sda/removable
 echo "$4" > $t/sys/class/drm/card0/device/device; echo 0x8086 > $t/sys/class/drm/card0/device/vendor
 mkdir -p $t/d/$5; ln -s $t/d/$5 $t/sys/class/drm/card0/device/driver; echo $t; }
chk(){ got=$(ELTO_PROBE_ROOT=$1 $H --tier); [ "$got" = "$2" ] && echo "PASS $3 -> $got" || { echo "FAIL $3 got $got want $2"; exit 1; }; }
chk "$(mk 3900000 2 1 0x2e22 i915 'Intel(R) Core(TM)2 Duo CPU E7500')" legacy "Core2Duo G45 4GB HDD"
chk "$(mk 2000000 2 1 0x2e22 i915 'Core2')" legacy "Core2Duo G45 2GB"
chk "$(mk 2000000 2 1 0x1912 i915 'Core i3')" reduced "2GB 2T HDD modern gpu"
chk "$(mk 16000000 8 0 0x1912 i915 'Core i7')" normal "modern SSD box"
chk "$(mk 16000000 8 0 0x5916 amdgpu 'Ryzen')" normal "modern amd"
echo ALL PASS
