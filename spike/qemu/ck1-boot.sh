#!/bin/bash
# ck1: fetch prebuilt linux-cachyos from the CachyOS mirror, verify its signature in a throwaway keyring (nothing installed, key not shipped),
# inspect baseline config, try early boot under -cpu Conroe / Penryn. Read-only probe: no repackaging yet.
set -x
mkdir -p /tmp/ck && cd /tmp/ck
B=https://mirror.cachyos.org/repo/x86_64/cachyos
curl -sS $B/ -o idx.html; ls -la idx.html
grep -oE 'href="linux-cachyos[a-z0-9-]*-[0-9][^"]*\.pkg\.tar\.zst"' idx.html | sort -u | head -30
P=$(grep -oE 'href="linux-cachyos-[0-9][^"]*-x86_64\.pkg\.tar\.zst"' idx.html | sed 's/href="//;s/"//' | sort -V | tail -1); echo "PKG=$P"
curl -sS -O $B/$P; curl -sS -O $B/$P.sig; ls -la $P*; sha256sum $P
export GNUPGHOME=$(mktemp -d); chmod 700 $GNUPGHOME
for ks in keyserver.ubuntu.com keys.openpgp.org; do gpg --keyserver hkps://$ks --recv-keys F3B607488DB35A47 && break; done
gpg --fingerprint F3B607488DB35A47
# cross-check: the same key inside CachyOS's own keyring package
curl -sS -O $B/cachyos-keyring-20240331-1-any.pkg.tar.zst; tar --zstd -xf cachyos-keyring-20240331-1-any.pkg.tar.zst usr/share/pacman/keyrings/ 2>&1 | head -3; ls usr/share/pacman/keyrings; gpg --show-keys --with-fingerprint usr/share/pacman/keyrings/cachyos.gpg 2>&1 | head -12
gpg --verify $P.sig $P 2>&1; echo "VERIFY_EXIT=$?"
tar --zstd -tf $P | grep -vE '/kernel/.*\.ko' | head -40
tar --zstd -tf $P | grep -c '\.ko'
tar --zstd -xf $P --wildcards 'usr/lib/modules/*/vmlinuz' 'usr/lib/modules/*/pkgbase' 'usr/share/licenses/*' '.PKGINFO' 2>&1 | head; cat .PKGINFO | head -40; ls -la usr/lib/modules/*/ usr/share/licenses 2>&1 | head
VM=$(ls usr/lib/modules/*/vmlinuz); file $VM
# config via IKCONFIG
ls /usr/src/linux-headers-*/scripts/extract-ikconfig 2>/dev/null | head -1
python3 - "$VM" <<'PY'
import sys,zlib,re
d=open(sys.argv[1],'rb').read()
i=d.find(b'IKCFG_ST')
print('IKCFG_ST at',i)
# vmlinuz is compressed; try decompress zstd via cmd later
PY
EXT=$(find /usr/src -name extract-ikconfig 2>/dev/null | head -1); echo "extract=$EXT"
# decompress bzImage payload (zstd) and look for config
python3 - "$VM" <<'PY'
import sys,subprocess
d=open(sys.argv[1],'rb').read()
for magic,name in [(b'\x28\xb5\x2f\xfd','zstd'),(b'\x1f\x8b\x08','gzip'),(b'\xfd7zXZ\x00','xz')]:
    i=d.find(magic); print(name,i)
    if i>0:
        open('/tmp/ck/payload.'+name,'wb').write(d[i:])
PY
for f in payload.zstd payload.gzip payload.xz; do [ -f $f ] || continue; case $f in *zstd) zstd -dc $f > vmlinux.raw 2>/dev/null;; *gzip) zcat $f > vmlinux.raw 2>/dev/null;; *xz) xzcat $f > vmlinux.raw 2>/dev/null;; esac; ls -la vmlinux.raw; [ -s vmlinux.raw ] && break; done
python3 - <<'PY'
import gzip,re
d=open('/tmp/ck/vmlinux.raw','rb').read()
i=d.find(b'IKCFG_ST'); print('IKCFG',i)
if i>0:
    j=d.find(b'IKCFG_ED',i)
    cfg=gzip.decompress(d[i+8:j]).decode()
    open('/tmp/ck/config','w').write(cfg)
    for k in ['CONFIG_X86_64_VERSION','CONFIG_GENERIC_CPU','CONFIG_MCORE2','CONFIG_MNATIVE','CONFIG_X86_NATIVE_CPU','CONFIG_LOCALVERSION','CONFIG_LTO','CONFIG_X86_64_V','CONFIG_PROCESSOR','CONFIG_CC_VERSION_TEXT','CONFIG_KERNEL_ZSTD','CONFIG_SCHED_CLASS_EXT','CONFIG_HZ=']:
        print([l for l in cfg.splitlines() if k in l and not l.startswith('# CONFIG_X') or (k in l and 'is not set' in l)][:6])
PY
strings -n 8 vmlinux.raw | grep -m3 'Linux version'
echo "== boot tests (kernel only, no rootfs: expect panic on VFS mount, which proves the CPU got through early boot)"
for cpu in Conroe Penryn qemu64; do
 echo "--- cpu $cpu"; timeout 150 qemu-system-x86_64 -accel tcg -cpu $cpu -m 1024 -smp 2 -kernel $VM -append "console=ttyS0 earlyprintk=serial panic=-1 loglevel=7" -display none -serial stdio -no-reboot 2>&1 | grep -aE "Linux version|Command line|Kernel panic|Unable to mount|x86/fpu|CPU:|illegal|unsupported|requires|Run /init|SMP|Brought up" | head -14
done
