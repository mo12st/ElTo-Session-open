#!/bin/bash
# Builds the ElTo LIVE ISO. Runs as root INSIDE an archlinux container (see .github/workflows/iso.yml).
# CONCEPT / TEST BUILD. Live user "elto" (locked password, autologin, passwordless sudo, live session only).
set -euxo pipefail
R=$(cd "$(dirname "$0")/.." && pwd)
OUT=${OUT:-/work/out}; WORK=${WORKDIR:-/work/w}
mkdir -p "$OUT" "$WORK"
pacman-key --init; pacman-key --populate archlinux
pacman -Syu --noconfirm archiso arch-install-scripts rsync base-devel git

# package set = the repo's own lists (session + services + fonts + apps), no windows layer, no AUR
RUNTIME=$(bash "$R/elto-packages/install.sh" --dry-run --with-apps | sed -n '/^(dry run/,$p' | tail -n +2 | tr -d '\r' | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -v '^$' | grep -v -x -E 'base|linux|linux-firmware|sudo|git|nano' | sort -u)
echo "$RUNTIME" > "$WORK/runtime.pkgs"
BUILD=$(sed 's/#.*$//' "$R/elto-packages/lists/90-build.packages" | tr -s ' \t' '\n' | grep -v '^$' | sort -u)

# 1. stage: install runtime + build deps into a scratch root, run the repo installers there, keep only what they created
S=$WORK/stage; mkdir -p $S
pacstrap -c $S base $RUNTIME $BUILD
touch $WORK/marker; sleep 2
mkdir -p $S/src; rsync -a --exclude .git "$R/" $S/src/
arch-chroot $S bash -c 'cd /src && bash session/install.sh'
(cd $S && find . -newer $WORK/marker \( -type f -o -type l \) ! -path './src/*' ! -path './var/*' ! -path './tmp/*' ! -path './run/*' ! -path './proc/*' ! -path './sys/*' ! -path './dev/*' ! -path './root/*' ! -path './usr/lib/udev/hwdb.bin' | sort) > $WORK/overlay.list
# drop anything a package owns (os-release, ...): mkarchiso would hit file conflicts, and identity stays Arch's
: > $WORK/overlay.f
while read -r f; do
  case "$f" in ./usr/lib/os-release|./etc/os-release|./etc/hostname|./etc/issue|./etc/issue.net) continue;; esac
  arch-chroot $S pacman -Qqo "/${f#./}" >/dev/null 2>&1 || echo "$f" >> $WORK/overlay.f
done < $WORK/overlay.list
mv $WORK/overlay.f $WORK/overlay.list
wc -l $WORK/overlay.list; head -50 $WORK/overlay.list

# 2. archiso profile = releng + ElTo
P=$WORK/profile; rm -rf $P; cp -r /usr/share/archiso/configs/releng $P
sed -i 's/^iso_name=.*/iso_name="elto-live"/; s/^iso_label=.*/iso_label="ELTO_LIVE"/; s/^iso_publisher=.*/iso_publisher="ElTo (test build)"/; s/^iso_application=.*/iso_application="ElTo live test ISO"/' $P/profiledef.sh
echo "$RUNTIME" >> $P/packages.x86_64
rsync -a --files-from=$WORK/overlay.list $S/ $P/airootfs/
ls -la $P/airootfs/usr/lib/os-release $P/airootfs/etc/os-release 2>&1 || true
grep -n 'os-release' $WORK/overlay.list || true
rm -rf $P/airootfs/usr/lib/os-release $P/airootfs/etc/os-release
# mkarchiso sets every airootfs file to 0644 unless profiledef lists it: restore the exec bit of everything that was executable in the chroot (#9: sddm-helper exit 126 on a 0644 elto-session)
: > $WORK/perms.txt
while read -r f; do
  [ -f "$S/$f" ] && [ ! -L "$S/$f" ] && [ -x "$S/$f" ] && echo "  [\"/${f#./}\"]=\"0:0:755\"" >> $WORK/perms.txt
done < $WORK/overlay.list
wc -l $WORK/perms.txt; head -30 $WORK/perms.txt
# live user, sddm autologin, graphical target
cat >> $P/airootfs/etc/passwd <<'E'
elto:x:1000:1000:ElTo live user:/home/elto:/bin/bash
E
cat >> $P/airootfs/etc/shadow <<'E'
elto:!:20000::::::
E
grep -q '^wheel' $P/airootfs/etc/group 2>/dev/null || true
cat >> $P/airootfs/etc/group <<'E'
elto:x:1000:
E
cat >> $P/airootfs/etc/gshadow <<'E'
elto:!::
E
install -d $P/airootfs/etc/sudoers.d $P/airootfs/home/elto $P/airootfs/etc/sddm.conf.d $P/airootfs/etc/systemd/system
echo 'elto ALL=(ALL) NOPASSWD: ALL' > $P/airootfs/etc/sudoers.d/elto-live
chmod 750 $P/airootfs/etc/sudoers.d
printf '[Autologin]\nUser=elto\nSession=elto.desktop\nRelogin=false\n' > $P/airootfs/etc/sddm.conf.d/zz-live.conf
ln -sf /usr/lib/systemd/system/sddm.service $P/airootfs/etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/graphical.target $P/airootfs/etc/systemd/system/default.target
rm -f $P/airootfs/etc/systemd/system/getty@tty1.service.d/autologin.conf 2>/dev/null || true
cat > $P/airootfs/etc/motd <<'E'
ElTo live test image. You are the live user "elto" (no password; sudo works without one).
Nothing is installed to disk. Changes are lost on reboot. Concept build, not a finished system.
E
# TEST BUILD ONLY: dump session diagnostics to the serial console 100 s after boot
install -d $P/airootfs/etc/systemd/system/multi-user.target.wants
cat > $P/airootfs/etc/systemd/system/elto-debug.service <<'UNIT'
[Unit]
Description=ElTo live test diagnostics to serial
[Service]
Type=simple
ExecStart=/bin/bash -c 'sleep 100; { echo ELTODBG-BEGIN; namei -l /usr/local/bin/elto-session; head -c 200 /usr/local/bin/elto-session | head -3; sudo -u elto test -x /usr/local/bin/elto-session && echo X-OK || echo X-FAIL; ls -l /usr/share/sddm/scripts/wayland-session; findmnt -no OPTIONS /; id elto; ls -ld /home/elto; cat /etc/sddm.conf.d/*.conf; ls /usr/share/wayland-sessions; loginctl list-sessions --no-pager; journalctl -u sddm -b --no-pager | tail -40; echo ELTODBG-END; } > /dev/ttyS0 2>&1'
[Install]
WantedBy=multi-user.target
UNIT
ln -sf /etc/systemd/system/elto-debug.service $P/airootfs/etc/systemd/system/multi-user.target.wants/elto-debug.service
install -d $P/airootfs/etc/tmpfiles.d; echo 'z /usr/lib/polkit-1/polkit-agent-helper-1 4755 root root -' > $P/airootfs/etc/tmpfiles.d/elto-polkit.conf
printf 'elto-live\n' > $P/airootfs/etc/hostname
sed -i 's|^\(file_permissions=(\)|\1\n  ["/home/elto"]="1000:1000:750"\n  ["/etc/sudoers.d"]="0:0:750"|' $P/profiledef.sh
sed -i "/^file_permissions=(/r $WORK/perms.txt" $P/profiledef.sh
grep -n -A12 "^file_permissions" $P/profiledef.sh | head -30
grep -q networkmanager $P/packages.x86_64 && ln -sf /usr/lib/systemd/system/NetworkManager.service $P/airootfs/etc/systemd/system/multi-user.target.wants/NetworkManager.service || true
mkdir -p $P/airootfs/etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/NetworkManager.service $P/airootfs/etc/systemd/system/multi-user.target.wants/NetworkManager.service

# 3. build
mkarchiso -v -w $WORK/mk -o "$OUT" $P
ls -la "$OUT"; sha256sum "$OUT"/*.iso | tee "$OUT/SHA256SUMS"
