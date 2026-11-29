# ElTo Install (archinstall preseed)

How ElTo gets onto a disk. Backend: archinstall (official Arch repos, GPL-3.0-only),
driven by `elto.json`, a partial preseed for the guided TUI. The user always picks the
disk layout and creates the user account in the TUI; nothing here auto-erases anything.

## What the preseed decides vs what the user decides

Preseeded (ElTo identity and defaults): GRUB bootloader (works on BIOS like the 2009
Core 2 Duo target, and UEFI; systemd-boot is UEFI-only), stock `linux` kernel, ext4 via
the guided disk screen, hostname `elto`, pipewire audio, en_US.UTF-8 locale with US
keyboard (Arabic selectable in the TUI), Africa/Cairo timezone (TUI-adjustable), swap
and NTP on, plus git/gcc/make needed by the post-install steps.

Always the user's: which disk and how (erase / alongside / manual), username, passwords,
optional encryption.

## What happens after the base install (custom_commands, chrooted)

1. Clone this repo (public, HTTPS) to /tmp/elto.
2. `elto-packages/install.sh` - the curated default package set (base, session, services, fonts).
3. `elto-core/install.sh` - identity (os-release, hostname, banner, logo), system defaults, behavior.
4. `session/install.sh` - the ElTo session itself (shell, KWin integration, SDDM theme, welcome).
5. `systemctl preset sddm NetworkManager bluetooth` - applies the ElTo Core preset.
6. Clean up /tmp/elto.

If a step fails, archinstall logs to /var/log/archinstall (its own guarantee).

## Running it

From the ElTo live session (or any Arch ISO): `archinstall --config elto.json`.
A live-session launcher (desktop icon / Welcome button) is designed but not built; it
touches the implementer's files and needs its own approval.

## Verification level (honest)

- L0: files written; elto.json validates as JSON; key names and the bootloader enum value
  verified against the archinstall 4.5 manual page and source (models/bootloader.py);
  the four repo paths used by custom_commands verified present on main.
- NOT run, NOT VM-tested, never installed anywhere. Real installs are L3 risk: no claim
  of working until the VM gate passes.

## VM gate before any real hardware

1. VM BIOS erase-install, reboot into installed ElTo (session starts, identity live).
2. VM UEFI install (GRUB EFI), same checks.
3. Alongside-install with a dummy OS: dummy OS still boots, data intact.
4. Abort before the summary step leaves the disk byte-identical.
5. Installed system: elto-core identity, preset services up, network up.
6. Live-USB rehearsal on the real 2009 PC before trusting it with a disk.

## Open points

- Stock `linux` kernel at install time; the elto kernel (kernel track) replaces it once
  the build pipeline exists.
- network_config deliberately not preseeded: the TUI's network step stays visible; verify
  its default on the first VM run.
- custom_commands reference repo paths; if any of the three install scripts move, update
  elto.json. This file is the single place.
- Plan B (Calamares re-skin from CachyOS's GPL fork, all CachyOS branding stripped,
  ElTo art only) stays a fallback if archinstall fails in practice.
