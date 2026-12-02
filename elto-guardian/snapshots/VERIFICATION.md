# VERIFICATION — ElTo Snapshots (Guardian Phase 3)

Honest status per the governance verification levels (docs/verification).
Date: 2026-12-02. **Overall level: L1.** Nothing below has run on Arch, on
btrfs, in a VM, or on hardware yet.

## Verified (real, reproducible) — L1

All run in the agent sandbox (a non-Arch, non-btrfs, non-systemd container):

- `bash -n` syntax check passes on `elto-snapshots`, `install.sh`,
  `gui/elto-snapshots-gui`.
- The three edited Calamares configs parse as YAML (`partition.conf`,
  `mount.conf`, `shellprocess_post.conf`); `gui/i18n.json` parses as JSON;
  `polkit/org.elto.snapshots.policy` parses as XML.
- Graceful degradation exercised for real: on a non-btrfs system
  `elto-snapshots status` prints "not btrfs" and exits 1; `list` explains
  snapper is not set up; unknown subcommand and `--help`/`--version` behave.
- Snapshot-table parsing exercised for real against representative
  `snapper list` output: rows decode to TSV with correct number/type/pre/
  date/description fields, and the snapshot count excludes the `#0` current
  entry (the exact convention elto-doctor's snapshot check uses).
- **GUI render (real pixels, sample data):**
  `gui-screenshot-L1-offscreen.png` was rendered from the actual
  `gui/SnapshotsView.qml` with Qt 6.12 offscreen (`QT_QPA_PLATFORM=offscreen`)
  in `previewMode`: header, status line, refresh button, snapshot rows with
  type badges, selection highlight, description field, create button, GRUB
  hint and the enabled two-step rollback button all render as designed in the
  soft-paper palette. This is **L1 evidence**: a real render of the real QML
  with sample data, **not** a VM screenshot and not proof of the Quickshell
  glue (`Main.qml`) or the backend calls.
- `pyside6-qmllint` on `SnapshotsView.qml`: no warnings beyond the repo-wide
  style note about `pragma ComponentBehavior: Bound`.
- Package availability re-verified on archlinux.org on 2026-12-02:
  `btrfs-progs` [core], `snapper` [extra], `snap-pac` 3.0.1-3 [extra],
  `grub-btrfs` 4.14-1 [extra], `inotify-tools` [extra]. All GPL-2.0/GPL-3.0.
  - https://archlinux.org/packages/extra/any/snap-pac/
  - https://archlinux.org/packages/extra/any/grub-btrfs/
- Calamares btrfs subvolume support (`btrfsSubvolumes` in mount.conf) is
  upstream Calamares since 2021 (calamares/calamares#1622, merged); the
  `@/@home/@cache/@log` scheme is the Manjaro/Ubuntu convention.

## NOT verified (the implementer's VM test list) — L2 candidates

Nothing below has run anywhere. A BIOS VM and a UEFI VM each need:

1. Fresh ElTo ISO build with this branch: `elto-packages/install.sh
   --dry-run` lists the 25-snapshots packages; the ISO boots.
2. Erase-install with defaults: root lands on btrfs; `findmnt /` shows
   `subvol=/@`, and `/home`, `/var/cache`, `/var/log` are their own
   subvolumes in `/etc/fstab`.
3. After install: `/etc/snapper/configs/root` exists with the ElTo policy
   (NUMBER_LIMIT=10, TIMELINE_CREATE=no); `systemctl is-enabled
   snapper-cleanup.timer grub-btrfsd.service` says enabled;
   `elto-snapshots status` reports the setup; elto-doctor's snapshot check
   now reports real snapshots instead of "not set up yet".
4. `pacman -S <anything>`: a pre/post snapshot pair appears (`elto-snapshots
   list`), and the GRUB menu at next boot shows them under the snapshots
   submenu (grub-btrfsd regenerated grub.cfg).
5. GRUB submenu: boot a snapshot entry read-only; the system comes up,
   `/var/log` is writable, session starts.
6. Rollback: change something visible (install a package, edit a file),
   `sudo elto-snapshots rollback <pre-id> --yes`, reboot: the change is gone,
   the pre-rollback root exists as `@pre-rollback-*`,
   `sudo elto-snapshots cleanup-backups --yes` removes it.
7. GUI on the installed system: `elto-snapshots-gui` opens, lists the real
   snapshots, create works through the pkexec prompt, rollback shows the
   confirm step and stages a reboot. Screenshot from the VM = L2 evidence.
8. Arabic: set ElTo Control language to ar_EG; the GUI shows Arabic strings.
9. ext4 manual install: `elto-snapshots setup` no-ops, GUI shows the
   "not configured" state, nothing else breaks.
10. BIOS boot (Core 2 Duo class target): same checks as 4-7 in a BIOS VM.

## NOT verified — L3

- Anything on physical hardware, including the Core 2 Duo / G45 target.
  Do not claim hardware support from a VM test.

## Known unverified risk spots (read before merging)

- The `@`-rotation rollback sequence (`cmd_rollback`) is reviewed line by
  line but has never executed; test 6 above is the proof. It is modeled on
  the established snapper-rollback approach for pinned-`@` GRUB layouts.
- Quickshell API details in `gui/Main.qml` (StdioCollector signal shapes)
  follow current Quickshell docs but have not run under Quickshell.
- `shellprocess_post.conf` runs `elto-snapshots setup` before the fstab/
  bootloader steps (sequence in settings.conf); that ordering is intentional
  but untested.
