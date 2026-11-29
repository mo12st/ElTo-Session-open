#!/bin/bash
# Permanent removal of the ElTo Plymouth splash. Run as root on an installed system.
# One-time bypass instead: at GRUB press e, append  plymouth.enable=0 disablehooks=plymouth
set -e
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
sed -i -E '/^HOOKS=/ s/ plymouth( |\))/\1/' /etc/mkinitcpio.conf
sed -i -E '/^GRUB_CMDLINE_LINUX_DEFAULT=/ { s/ ?quiet//; s/ ?splash//; s/=" +/="/ }' /etc/default/grub
if command -v plymouth-set-default-theme >/dev/null 2>&1; then
  prev=$(plymouth-set-default-theme --list | grep -vx elto | head -1)
  [ -n "$prev" ] && plymouth-set-default-theme "$prev" || plymouth-set-default-theme --reset || true
fi
mkinitcpio -P
grub-mkconfig -o /boot/grub/grub.cfg
echo "ElTo Plymouth removed"
