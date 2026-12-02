# ElTo Backup

`elto-backup` (POSIX sh) plus `BackupPage.qml` in ElTo Control (System > Backup, deep link `elto-control backup`).

- Engine: **rsync** (GPL-3.0-or-later, Arch `core`). Dated snapshot folders on an external disk; unchanged files are hard links.
- Schedule: systemd **user timer** (`elto-backup timer on`), daily or weekly, `Persistent=true`, nice 19, idle I/O. No daemon of ours.
- Safety: writes only to a folder carrying `.elto-backup-id` (so an unplugged disk never fills the system disk); refuses under 1 GB free; failed runs stay as `*.partial`.
- Restore test: samples up to 100 files, restores them to a temp folder, checks sha256 taken at backup time.
- Restore: `elto-backup restore SNAPSHOT PATH FOLDER` (never overwrites).
- **Not encrypted, no compression, no dedupe across renames.** Borg (BSD-3-Clause, `extra`) would add those; not built here (needs the Core 2 Duo to run Python, and was not tested).

Level: engine L1 (real run in a Linux sandbox, not the ElTo VM). Page: L0 (code only, never rendered). See hand-off notes.
