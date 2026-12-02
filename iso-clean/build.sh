#!/bin/bash
# Builds the ElTo LIVE ISO. Runs as root INSIDE an archlinux container (see .github/workflows/iso.yml).
# Clean live image: live user "elto" (locked password, SDDM autologin, NO sudo rights), root locked, no sshd, no getty autologin.
# Source repo = $SRC (default: the checkout next to this script); ElTo-Session-open main is checked out by .github/workflows/iso.yml.
set -euxo pipefail
R=${SRC:?SRC must point at the ElTo-Session-open checkout}
OUT=${OUT:-/work/out}; WORK=${WORKDIR:-/work/w}
mkdir -p "$OUT" "$WORK"
pacman-key --init; pacman-key --populate archlinux
pacman -Syu --noconfirm archiso arch-install-scripts rsync base-devel git
# Calamares (graphical installer): built from the verified upstream tarball; iso-clean/calamares/ONLY makes the run stop right after this step (build experiment)
CAL=$WORK/cal-root; mkdir -p $CAL
bash "$R/iso-clean/calamares/build-calamares.sh" $CAL 2>&1 | tail -n 60
test -x $CAL/usr/bin/calamares
if [ -f "$R/iso-clean/calamares/ONLY" ]; then echo "CALAMARES BUILD OK (experiment stop)"; du -sh $CAL; exit 1; fi

# package set = the repo's own lists (session + services + fonts + apps), no windows layer, no AUR
RUNTIME=$(bash "$R/elto-packages/install.sh" --dry-run --with-apps --with-store --with-settings | sed -n '/^(dry run/,$p' | tail -n +2 | tr -d '\r' | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -v '^$' | grep -v -x -E 'base|linux|linux-firmware|sudo|git|nano' | sort -u)
echo "$RUNTIME" > "$WORK/runtime.pkgs"
BUILD=$(sed 's/#.*$//' "$R/elto-packages/lists/90-build.packages" | tr -s ' \t' '\n' | grep -v '^$' | sort -u)

# 1. stage: install runtime + build deps into a scratch root, run the repo installers there, keep only what they created
S=$WORK/stage; mkdir -p $S
pacstrap -c $S base $RUNTIME $BUILD
touch $WORK/marker; sleep 2
mkdir -p $S/src; rsync -a --exclude .git "$R/" $S/src/
# elto-guardian/install.sh too: elto-doctor, persistent journald, capped coredumps belong on the ISO
arch-chroot $S bash -c 'cd /src && bash session/install.sh && bash elto-discovery/store/install.sh && bash elto-guardian/install.sh'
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
# graphical installer (Calamares) + ElTo branding and launcher
CC=$R/iso-clean/calamares
rsync -a $CAL/ $P/airootfs/
install -d $P/airootfs/etc/calamares/modules $P/airootfs/usr/share/calamares/branding $P/airootfs/usr/local/libexec $P/airootfs/usr/local/bin $P/airootfs/etc/polkit-1/rules.d $P/airootfs/usr/share/applications $P/airootfs/usr/share/icons/hicolor/128x128/apps
cp $CC/etc/settings.conf $P/airootfs/etc/calamares/settings.conf
cp $CC/etc/modules/*.conf $P/airootfs/etc/calamares/modules/
rm -rf $P/airootfs/usr/share/calamares/branding/elto; cp -r $CC/branding/elto $P/airootfs/usr/share/calamares/branding/elto
install -m755 $CC/bin/elto-install $P/airootfs/usr/local/bin/elto-install
install -m755 $CC/bin/elto-install-root $P/airootfs/usr/local/libexec/elto-install-root
# live session only: no lock-out. The live user has no password, so the lock screen unlocks for it without one,
# and idle/resume lock is off. Both files are removed by the installer (shellprocess_post), so an installed system locks normally.
install -d $P/airootfs/etc/pam.d $P/airootfs/etc/xdg
printf '#%%PAM-1.0\nauth       sufficient   pam_succeed_if.so user = elto quiet\nauth       include      system-local-login\naccount    include      system-local-login\npassword   include      system-local-login\nsession    include      system-local-login\n' > $P/airootfs/etc/pam.d/kde
printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > $P/airootfs/etc/xdg/kscreenlockerrc
install -m644 $CC/49-elto-installer.rules $P/airootfs/etc/polkit-1/rules.d/49-elto-installer.rules
install -m644 $CC/elto-install.desktop $P/airootfs/usr/share/applications/elto-install.desktop
install -m644 $CC/branding/elto/icon.png $P/airootfs/usr/share/icons/hicolor/128x128/apps/elto-install.png
echo "kpmcore yaml-cpp libpwquality qt6-svg qt6-declarative qt6-wayland kcoreaddons ki18n polkit-qt6 python boost-libs icu grub efibootmgr dosfstools e2fsprogs parted gptfdisk rsync mtools" | tr ' ' '\n' >> $P/packages.x86_64
# zram swap (approved scope): half of RAM, zstd, high priority. unpackfs copies it to the installed system too.
echo zram-generator >> $P/packages.x86_64
install -d $P/airootfs/etc/systemd
printf '[zram0]\nzram-size = ram / 2\ncompression-algorithm = zstd\nswap-priority = 100\nfs-type = swap\n' > $P/airootfs/etc/systemd/zram-generator.conf
ls -la $P/airootfs/usr/lib/os-release $P/airootfs/etc/os-release 2>&1 || true
grep -n 'os-release' $WORK/overlay.list || true
rm -rf $P/airootfs/usr/lib/os-release $P/airootfs/etc/os-release
# mkarchiso sets every airootfs file to 0644 unless profiledef lists it: restore the exec bit of everything that was executable in the chroot (#9: sddm-helper exit 126 on a 0644 elto-session)
: > $WORK/perms.txt
while read -r f; do
  [ -f "$S/$f" ] && [ ! -L "$S/$f" ] && [ -x "$S/$f" ] && echo "  [\"/${f#./}\"]=\"0:0:755\"" >> $WORK/perms.txt
done < $WORK/overlay.list
wc -l $WORK/perms.txt; head -30 $WORK/perms.txt
(cd $CAL && find . -type f -perm -u+x | sed 's|^\.||') | while read -r f; do echo "  [\"$f\"]=\"0:0:755\"" >> $WORK/perms.txt; done
echo '  ["/usr/local/bin/elto-install"]="0:0:755"' >> $WORK/perms.txt
echo '  ["/usr/local/libexec/elto-install-root"]="0:0:755"' >> $WORK/perms.txt
# CLEAN the releng profile: no ssh server, no root autologin, root locked, no debug units
rm -f $P/airootfs/etc/systemd/system/multi-user.target.wants/sshd.service $P/airootfs/etc/ssh/sshd_config.d/10-archiso.conf
rm -rf $P/airootfs/etc/systemd/system/getty@tty1.service.d
sed -i '/^openssh$/d' $P/packages.x86_64
sed -i 's/^root:[^:]*:/root:!*:/' $P/airootfs/etc/shadow
rm -f $P/airootfs/etc/sudoers.d/* 2>/dev/null || true
# plasma-workspace (settings modules only) ships Plasma sessions: ElTo is the only session. NoExtract at build time, a hook for later pacman updates.
sed -i '/^\[options\]/a NoExtract = usr/share/wayland-sessions/plasma*.desktop usr/share/xsessions/plasma*.desktop etc/xdg/autostart/org.kde.plasmashell.desktop etc/xdg/autostart/powerdevil.desktop etc/xdg/autostart/kaccess.desktop etc/xdg/autostart/org.kde.discover.notifier.desktop etc/xdg/autostart/org.kde.plasma-fallback-session-restore.desktop etc/xdg/autostart/gmenudbusmenuproxy.desktop etc/xdg/autostart/xembedsniproxy.desktop etc/xdg/autostart/baloo_file.desktop' $P/pacman.conf
install -d $P/airootfs/etc/pacman.d/hooks
printf '[Trigger]\nOperation = Install\nOperation = Upgrade\nType = Path\nTarget = usr/share/wayland-sessions/plasma*.desktop\nTarget = usr/share/xsessions/plasma*.desktop\nTarget = etc/xdg/autostart/org.kde.plasmashell.desktop\nTarget = etc/xdg/autostart/powerdevil.desktop\nTarget = etc/xdg/autostart/kaccess.desktop\nTarget = etc/xdg/autostart/baloo_file.desktop\nTarget = etc/xdg/autostart/org.kde.discover.notifier.desktop\nTarget = etc/xdg/autostart/org.kde.plasma-fallback-session-restore.desktop\nTarget = etc/xdg/autostart/gmenudbusmenuproxy.desktop\nTarget = etc/xdg/autostart/xembedsniproxy.desktop etc/xdg/autostart/baloo_file.desktop\n\n[Action]\nDescription = ElTo is the only session: removing Plasma session entries\nWhen = PostTransaction\nExec = /usr/bin/sh -c "rm -f /usr/share/wayland-sessions/plasma*.desktop /usr/share/xsessions/plasma*.desktop /etc/xdg/autostart/org.kde.plasmashell.desktop /etc/xdg/autostart/powerdevil.desktop /etc/xdg/autostart/kaccess.desktop /etc/xdg/autostart/baloo_file.desktop /etc/xdg/autostart/org.kde.discover.notifier.desktop /etc/xdg/autostart/org.kde.plasma-fallback-session-restore.desktop /etc/xdg/autostart/gmenudbusmenuproxy.desktop /etc/xdg/autostart/xembedsniproxy.desktop"\n' > $P/airootfs/etc/pacman.d/hooks/90-elto-no-plasma-session.hook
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
# no passwordless sudo in this variant (live user has no sudo rights)
chmod 750 $P/airootfs/etc/sudoers.d
printf '[Autologin]\nUser=elto\nSession=elto.desktop\nRelogin=false\n' > $P/airootfs/etc/sddm.conf.d/zz-live.conf
ln -sf /usr/lib/systemd/system/sddm.service $P/airootfs/etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/graphical.target $P/airootfs/etc/systemd/system/default.target
rm -f $P/airootfs/etc/systemd/system/getty@tty1.service.d/autologin.conf 2>/dev/null || true
cat > $P/airootfs/etc/motd <<'E'
ElTo live test image. You are the live user "elto" (no password, no sudo).
Nothing is installed to disk. Changes are lost on reboot. Concept build, not a finished system.
E
install -d $P/airootfs/etc/systemd/system/multi-user.target.wants
install -d $P/airootfs/etc/tmpfiles.d; echo 'z /usr/lib/polkit-1/polkit-agent-helper-1 4755 root root -' > $P/airootfs/etc/tmpfiles.d/elto-polkit.conf
printf 'elto-live\n' > $P/airootfs/etc/hostname
sed -i 's|^\(file_permissions=(\)|\1\n  ["/home/elto"]="1000:1000:750"\n  ["/etc/sudoers.d"]="0:0:750"|' $P/profiledef.sh
sed -i "/^file_permissions=(/r $WORK/perms.txt" $P/profiledef.sh
grep -n -A12 "^file_permissions" $P/profiledef.sh | head -30
grep -q networkmanager $P/packages.x86_64 && ln -sf /usr/lib/systemd/system/NetworkManager.service $P/airootfs/etc/systemd/system/multi-user.target.wants/NetworkManager.service || true
mkdir -p $P/airootfs/etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/NetworkManager.service $P/airootfs/etc/systemd/system/multi-user.target.wants/NetworkManager.service

# 2b. ElTo boot menu (BIOS syslinux + GRUB): own splash art, title "ElTo live", entries: live + safe graphics. No Arch logo.
cp "$R/iso-clean/splash.png" $P/syslinux/splash.png
cat > $P/syslinux/archiso_head.cfg <<'E'
UI vesamenu.c32
SERIAL 0 115200
MENU TITLE ElTo live
MENU BACKGROUND splash.png
TIMEOUT 300
MENU WIDTH 60
MENU MARGIN 4
MENU ROWS 4
MENU VSHIFT 14
MENU TABMSGROW 21
MENU CMDLINEROW 21
MENU HELPMSGROW 22
MENU HELPMSGENDROW 29
MENU COLOR border       30;44   #00000000    #00000000   none
MENU COLOR title        1;36;44 #ff2b4a38    #00000000   std
MENU COLOR sel          7;37;40 #ffffffff    #ff3e6b4f   all
MENU COLOR unsel        37;44   #ff2b4a38    #00000000   std
MENU COLOR help         37;40   #ff2b4a38    #00000000   none
MENU COLOR timeout_msg  37;40   #ff3e6b4f    #00000000   none
MENU COLOR timeout      1;37;40 #ff3e6b4f    #00000000   none
MENU COLOR msg07        37;40   #ff3e6b4f    #00000000   std
MENU COLOR tabmsg       31;40   #ff3e6b4f    #00000000   std
E
cat > $P/syslinux/archiso_sys-linux.cfg <<'E'
LABEL elto
MENU LABEL Install ElTo
LINUX /%INSTALL_DIR%/boot/x86_64/vmlinuz-linux
INITRD /%INSTALL_DIR%/boot/x86_64/initramfs-linux.img
APPEND archisobasedir=%INSTALL_DIR% archisosearchuuid=%ARCHISO_UUID%

LABEL elto-live
MENU LABEL ElTo live (try without installing)
LINUX /%INSTALL_DIR%/boot/x86_64/vmlinuz-linux
INITRD /%INSTALL_DIR%/boot/x86_64/initramfs-linux.img
APPEND archisobasedir=%INSTALL_DIR% archisosearchuuid=%ARCHISO_UUID% elto.live=1

LABEL elto-safe
MENU LABEL ElTo live (safe graphics)
LINUX /%INSTALL_DIR%/boot/x86_64/vmlinuz-linux
INITRD /%INSTALL_DIR%/boot/x86_64/initramfs-linux.img
APPEND archisobasedir=%INSTALL_DIR% archisosearchuuid=%ARCHISO_UUID% elto.safe=1
E
printf 'INCLUDE archiso_head.cfg\nDEFAULT elto\nTIMEOUT 150\nINCLUDE archiso_sys-linux.cfg\n' > $P/syslinux/archiso_sys.cfg
# keep releng syslinux.cfg and its whichsys step untouched
echo "== syslinux.cfg"; cat $P/syslinux/syslinux.cfg; ls $P/syslinux
# GRUB (UEFI/loopback menus): rename and add the safe-graphics entry as a copy of the first one
for g in $P/grub/grub.cfg $P/grub/loopback.cfg; do
  [ -f "$g" ] || continue
  sed -i 's/Arch Linux install medium/ElTo live/g; s/Arch Linux/ElTo/g' "$g"
  perl -0pi -e 's/(menuentry "ElTo live[^\n]*\{.*?\n\}\n)/my $a=$1; my $b=$a; $b =~ s{ElTo live}{ElTo live (safe graphics)}; $b =~ s{--id \x27[^\x27]*\x27}{--id \x27elto-safe\x27}; $b =~ s{(\n\s*linux [^\n]*)}{$1 elto.safe=1}; $a.$b/se' "$g"
done
sed -i 's/Arch Linux install medium/ElTo live/g' $P/efiboot/loader/entries/*.conf 2>/dev/null || true
echo "== boot menu files"; grep -rn "Arch Linux\|ElTo\|nomodeset\|DEFAULT" $P/syslinux/*.cfg $P/grub/*.cfg $P/efiboot/loader/entries/*.conf $P/efiboot/loader/loader.conf 2>&1 | cut -c1-200
# 3. build
mkarchiso -v -w $WORK/mk -o "$OUT" $P
ls -la "$OUT"; sha256sum "$OUT"/*.iso | tee "$OUT/SHA256SUMS"

# 4. assertions on the profile (fail the build if the clean rules are broken)
if grep -rIl "NOPASSWD" $P/airootfs/etc 2>/dev/null | grep -q .; then echo "FAIL: NOPASSWD found in the image"; exit 1; fi
if ls $P/airootfs/etc/systemd/system/multi-user.target.wants/ | grep -qi 'sshd\|elto-debug\|debug'; then echo "FAIL: ssh or debug unit enabled"; exit 1; fi
if grep -qx openssh $P/packages.x86_64; then echo "FAIL: openssh in package list"; exit 1; fi
grep -q '^root:!' $P/airootfs/etc/shadow || { echo "FAIL: root is not locked"; exit 1; }
echo "clean-profile assertions passed"
# 5. Trail as the folder opener (report only, never fails the build)
echo "== trail check"
ls -la $P/airootfs/usr/share/applications/trail.desktop $P/airootfs/etc/xdg/mimeapps.list 2>&1 | cut -c1-120 || true
grep -h "inode/directory" $P/airootfs/etc/xdg/*mimeapps*.list 2>&1 | cut -c1-80 || true
ls $P/airootfs/etc/xdg/ 2>&1 | grep -i mime || true
grep -h "^Exec=" $P/airootfs/usr/share/applications/trail.desktop 2>&1 | cut -c1-120 || true
ls $P/airootfs/opt/elto-session/elto-files 2>&1 | tr '\n' ' '; echo || true
arch-chroot $S sh -c 'for c in quickshell python3 xdg-mime; do printf "%s=" $c; command -v $c || echo MISSING; done; XDG_CURRENT_DESKTOP=KDE xdg-mime query default inode/directory; ls /usr/share/applications | grep -i mimeapps' 2>&1 | cut -c1-120 || true
true
