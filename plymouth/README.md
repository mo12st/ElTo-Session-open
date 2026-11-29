# ElTo boot splash (Plymouth)

Theme `plymouth/elto/` (animation frames are throbber-NNNN.png; two-step plays those at boot): the snail and "ELTO OS" on dark green with one gentle
pulse (two-step plugin). Installed to `/usr/share/plymouth/themes/elto/` by
`session/install.sh`, only when the `plymouth` package is present.

install.sh changes (idempotent, originals saved as `*.elto-bak` once):
- `/etc/mkinitcpio.conf`: `plymouth` added to HOOKS after `udev` (udev hooks kept).
- `/etc/default/grub`: `quiet splash` added to GRUB_CMDLINE_LINUX_DEFAULT.
- `plymouth-set-default-theme -R elto`, then `grub-mkconfig`.

## Rollback
1. One boot, no changes: at GRUB press `e`, append `plymouth.enable=0 disablehooks=plymouth`, boot.
2. Permanent: `sudo /usr/share/plymouth/themes/elto/rollback.sh`
   (removes the hook and `quiet splash`, resets the theme, runs `mkinitcpio -P` and `grub-mkconfig`).
   Or restore the `*.elto-bak` copies and rebuild.

If KMS does not start, Plymouth falls back to text and boot is unaffected.
