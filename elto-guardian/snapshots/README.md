# ElTo Snapshots — Guardian Phase 3: snapshots, rollback and boot recovery

Snapshots are **not a new system**. They are four mature, standard Arch
mechanisms wired together, each independently removable:

| Piece | What it is | Package (Arch repo) |
|---|---|---|
| btrfs root | `@`, `@home`, `@cache`, `@log` subvolumes (Calamares) | `btrfs-progs` (core) |
| Snapshot manager | snapper `root` config with the ElTo policy: no hourly timeline, ~10 rolling numbered snapshots (owner decision 2026-11-27), no quota groups, no background comparison (Core 2 Duo budget) | `snapper` (extra) |
| Automatic snapshots | snap-pac's pacman hooks: pre/post snapshot pair around every transaction | `snap-pac` (extra) |
| Boot recovery | `ElTo snapshots` GRUB submenu: every snapshot is a bootable read-only entry; `grub-btrfsd` refreshes the menu when snapshots change | `grub-btrfs` + `inotify-tools` (extra) |

On top of those, this directory adds only ElTo's own glue:

- `elto-snapshots` — one small bash command: `status`, `list`, `create`,
  `rollback`, `cleanup-backups`, `setup`. Read-only subcommands work as any
  user; changes need root (pkexec from the GUI, sudo from a terminal).
- `gui/` — the ElTo Snapshots window (Quickshell, same conventions as ElTo
  Control). List, create, two-step rollback with a reboot button. English and
  Egyptian Arabic from day one (`i18n.json`), language follows ElTo Control's
  setting. No daemon: everything runs on demand and the window exits on close.
- `polkit/org.elto.snapshots.policy` — pkexec prompt text for changes.
- `config/snapper-root.conf` — the tuned snapper policy.

All packages are free software from the official Arch repos (GPL-2.0 /
GPL-3.0), verified on archlinux.org on 2026-12-02. The GUI icon
(`gui/elto-snapshots.svg`) is original ElTo art, GPL-3.0-or-later. No copied
Windows/Apple assets anywhere.

## The layout decision that matters

Calamares pins `rootflags=subvol=@` in GRUB, so `snapper rollback` (built for
SUSE's flat layout) cannot switch the running system. `elto-snapshots
rollback <id>` instead rotates the `@` subvolume itself on the btrfs top
level:

1. CoW-snapshot `@/.snapshots/<id>/snapshot` to a new `@` (writable),
2. move the `.snapshots` store into it (all history survives),
3. rename the old root to `@pre-rollback-<date>` — a free backup,

and asks for a reboot. `/home`, `/var/log` and `/var/cache` are separate
subvolumes, so user data and logs are untouched and a read-only snapshot boot
still works. Backups are removed with `elto-snapshots cleanup-backups`.

## Usage

```
sudo ./elto-guardian/snapshots/install.sh        # install (idempotent)
elto-snapshots status                            # health, any user
elto-snapshots list                              # snapshots
sudo elto-snapshots create "before the big update"
sudo elto-snapshots rollback 7 --yes             # then reboot
sudo elto-snapshots cleanup-backups --yes        # drop @pre-rollback-* roots
elto-snapshots-gui                               # the window (menu: "ElTo Snapshots")
sudo ./elto-guardian/snapshots/install.sh --uninstall
```

From the repo without installing (repo-run, like ElTo Control):

```
ELTO_ROOT=$PWD/elto-guardian/snapshots/gui ./elto-guardian/snapshots/gui/elto-snapshots-gui
```

## Integration points (what the ISO/installer tracks see)

- `elto-packages/lists/25-snapshots.packages` — the five packages; added to
  the default set in `elto-packages/install.sh`.
- `session/install.sh` — one added line installs this component into the
  staging root; `elto-snapshots setup` no-ops there (not btrfs).
- `iso-clean/calamares/etc/modules/partition.conf` — btrfs default (ext4
  stays available; snapshots then disable gracefully).
- `iso-clean/calamares/etc/modules/mount.conf` — the `@*` subvolumes.
- `iso-clean/calamares/etc/modules/shellprocess_post.conf` — one added line
  runs `elto-snapshots setup --quiet` in the target chroot, before the
  bootloader step, so the first installed GRUB already lists the submenu.

## What it deliberately does not do

- No timeline snapshots, no quota groups, no background diffing: the target
  is a Core 2 Duo. Disk safety comes from the ~10-snapshot rolling cap and
  `EMPTY_PRE_POST` cleanup, not from space accounting.
- No snapshotting of `/home`. Rolling back the system must never roll back
  the user's files.
- No new daemon of our own; `grub-btrfsd` is the only watcher and it is
  stock Arch packaging.

## Known limitations

- The GUI keeps the soft-paper palette (ElTo's shipped default) instead of
  tracking live World theme changes; token binding can come later.
- Rollback rotates `@` but GRUB's own `grub.cfg` inside the new root is the
  one from snapshot time; `grub-btrfsd` refreshes it after the first boot.
- `cleanup-backups` deletes whole backup roots; it does not yet warn when one
  still holds the only copy of a file the user edited after the rollback.
