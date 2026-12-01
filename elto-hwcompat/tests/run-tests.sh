#!/bin/sh
# Tests for elto-hwprobe using synthetic /sys + /proc fixtures. No real GPU needed.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
PROBE="$HERE/../elto-hwprobe"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0; fail=0

mk_fixture() { # name vendor device driver ram_kb cores
  f="$T/$1"; mkdir -p "$f/sys/class/drm/card0/device" "$f/proc"
  if [ -n "$3" ]; then
    printf '0x%s\n' "$2" > "$f/sys/class/drm/card0/device/vendor"
    printf '0x%s\n' "$3" > "$f/sys/class/drm/card0/device/device"
    printf '1\n' > "$f/sys/class/drm/card0/device/boot_vga"
    mkdir -p "$f/sys/bus/pci/drivers/$4"
    ln -s "../../../bus/pci/drivers/$4" "$f/sys/class/drm/card0/device/driver"
  fi
  printf 'MemTotal: %s kB\n' "$5" > "$f/proc/meminfo"
  i=0; : > "$f/proc/cpuinfo"; while [ $i -lt "$6" ]; do echo "processor : $i" >> "$f/proc/cpuinfo"; i=$((i+1)); done
}

check() { # name fixture expect_tier [override]
  HOME="$T/home-$1"; mkdir -p "$HOME/.config/elto"
  [ -n "${4:-}" ] && printf '{ "options": { "effectsTier": "%s" } }\n' "$4" > "$HOME/.config/elto/theme.json"
  got=$(ELTO_HWPROBE_SYSROOT="$T/$2" ELTO_HWPROBE_OUT="$T/out-$1.json" HOME="$HOME" "$PROBE" --tier)
  if [ "$got" = "$3" ]; then pass=$((pass+1)); echo "ok   $1 -> $got"
  else fail=$((fail+1)); echo "FAIL $1 -> $got (expected $3)"; fi
}

# G45 (GMA 4500, device 2e42), 4GB, 2 cores -> minimal
mk_fixture g45 8086 2e42 i915 4096000 2
# Modern AMD dGPU, 16GB, 8 cores -> full
mk_fixture amdgpu 1002 743f amdgpu 16777000 8
# No DRM card at all, 2GB, 1 core -> minimal
mk_fixture nodrm "" "" "" 2048000 1
# Tiger Lake iGPU (9a49, not in old lists) but only 2GB RAM -> reduced by RAM rule
mk_fixture tgl-lowram 8086 9a49 i915 2048000 4
# Sandy Bridge (0116), 8GB -> reduced
mk_fixture snb 8086 0116 i915 8192000 4
# virtio VM GPU, 8GB -> reduced
mk_fixture vm 1af4 1050 virtio_gpu 8192000 4

check g45 g45 minimal
check amdgpu amdgpu full
check nodrm nodrm minimal
check lowram tgl-lowram reduced
check snb snb reduced
check vm vm reduced
check override g45 full full

# Haswell GT2 (0412), 8GB -> reduced (gen7.5)
mk_fixture hsw 8086 0412 i915 8192000 4
check hsw hsw reduced
# Ironlake (0046), 4GB -> minimal (gen5)
mk_fixture ilk 8086 0046 i915 4096000 2
check ilk ilk minimal
# Unknown/new i915 device (not in pre-gen8 tables) with 16GB -> full
mk_fixture newgpu 8086 4c8a i915 16777000 8
check newgpu newgpu full
# i915 bound but PCI ID unreadable -> reduced (safe middle)
mk_fixture noid 8086 0000 i915 8192000 4
rm -f "$T/noid/sys/class/drm/card0/device/device"
check noid noid reduced

echo "passed: $pass, failed: $fail"
[ "$fail" = 0 ]
