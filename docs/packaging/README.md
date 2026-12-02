# ElTo packages and release channels

Status: **implemented in this branch, not yet run in CI, not published.** See [VERIFICATION.md](VERIFICATION.md) for what has and has not been proven. Nothing here is a stable release.

## Packages

| Package | What it is |
|---|---|
| `elto-session` | The session: KWin + Quickshell shell, Control, Trail, themes, lock screen, SDDM greeter, snapshots tooling, polkit policies. Registers `elto` and `recovery` Wayland sessions. |
| `elto-settings` | The KDE settings modules behind ElTo Control > System (list `35-settings`: plasma-desktop, kscreen, plasma-nm, ...). Optional for the session; its pages are disabled without it. |
| `elto` | Metapackage: `elto-session` + `elto-settings` (same version) + the light default apps from `40-apps`. Firefox is an optional dependency, not installed by default. |
| `elto-plymouth` | Boot splash theme files only. It does not edit the initramfs or kernel arguments. |

Runtime dependencies are generated from `elto-packages/lists/` (`elto-session`: 10-session, 20-services, 30-fonts; `elto-settings`: 35-settings; `elto`: 40-apps without Firefox), the same lists the ISO uses. What each dependency is for, with evidence and open questions: [DEPENDENCIES.md](DEPENDENCIES.md). Snapshots (`snapper`, `btrfs-progs`, `snap-pac`, `grub-btrfs`), the store (`discover`, `flatpak`) and the splash are optional dependencies and are never forced.

What the packages deliberately do **not** do: change `/usr/lib/os-release`, `/etc/hostname` or `/etc/issue`; change the setuid bit of `polkit-agent-helper-1`; edit `mkinitcpio.conf` or GRUB; enable services; add a Flathub remote; shadow Dolphin; mask `plasma-plasmashell.service`; run `elto-snapshots setup`; touch anything under `$HOME`. The ISO build still uses `session/install.sh`, which does some of these. `packaging/scripts/drift-check.sh` compares the two on every CI run, with the intentional differences in `packaging/arch/drift-allowlist.txt`.

System defaults shipped as config files (`/etc/xdg/kdeglobals`, `kwinrc`, `plasmashellrc`, `mimeapps.list`, `/etc/sddm.conf.d/elto.conf`, the welcome autostart entry) are pacman `backup` files: your edits are kept (`.pacnew` on upgrade, `.pacsave` on removal). They are system-wide, so they also affect other desktops on the same machine.

## Channels

| | stable | testing |
|---|---|---|
| Audience | normal users | developer, testers |
| pacman section | `[elto]` | `[elto-testing]` |
| Source | one pinned git commit (the release tag), fetched from GitHub | the tip of `main` that passed `pkg-ci` |
| Version | `2026.12.0-1` style | `2026.12.0.r<commits>.g<sha>-1` (sorts above the stable of the same base) |
| Signed by | the maintainer's stable key, on his machine | a separate testing key held as a protected GitHub secret |
| Published | only by the maintainer, after the manual release process | automatically after CI passes, if enabled |

Enable **one** channel at a time.

## Install

The repository URLs below are the planned location (GitHub Pages of `mo12st/elto-repo`). They do not exist until the repo is created and the first signed repository is pushed.

```
# 1. trust the key (verify the fingerprint against the one published in the repo README and the project page)
sudo pacman-key --recv-keys <STABLE_KEY_FINGERPRINT> --keyserver hkps://keyserver.ubuntu.com   # or: curl -O https://mo12st.github.io/elto-repo/elto.gpg && sudo pacman-key --add elto.gpg
sudo pacman-key --lsign-key <STABLE_KEY_FINGERPRINT>

# 2. add to /etc/pacman.conf (above the other sections is not needed; add at the end)
[elto]
SigLevel = Required DatabaseRequired
Server = https://mo12st.github.io/elto-repo/stable/$arch

# 3. install and update
sudo pacman -Syu elto-session      # minimal session (System settings pages disabled)
# or: sudo pacman -S elto           # session + settings modules + light default apps
# optional: sudo pacman -S firefox
sudo systemctl enable sddm.service # once, if you want the graphical login; then choose "ElTo"
```

Normal updates are `sudo pacman -Syu`. Do not lower `SigLevel`. If a key or signature error appears, see Troubleshooting; never "fix" it with `TrustAll` or `Never`.

## Switch channel

Edit `/etc/pacman.conf`: replace the `[elto]` block with `[elto-testing]` (name, `Server = .../testing/$arch`, and trust the testing key the same way), then `sudo pacman -Syu`. Going back from testing to stable is a downgrade: `sudo pacman -Syuu`.

## Downgrade and recovery

Old versions stay in the repository (`.../x86_64/`) and in `/var/cache/pacman/pkg/`:
```
sudo pacman -U /var/cache/pacman/pkg/elto-session-<old>.pkg.tar.zst /var/cache/pacman/pkg/elto-<old>.pkg.tar.zst
# or fetch from the repository:  sudo pacman -U https://mo12st.github.io/elto-repo/stable/x86_64/elto-session-<old>-x86_64.pkg.tar.zst
```
If the ElTo session does not start, choose the **recovery** session on the login screen, or switch to another desktop/TTY and downgrade as above. Add `elto-session` to `IgnorePkg` in `pacman.conf` to hold a version.

## Remove

`sudo pacman -R elto elto-plymouth elto-session`. Files in `$HOME` are untouched. Edited `/etc` defaults are kept as `.pacsave`. Dependencies installed with it stay unless you use `-s`.

## Troubleshooting

- `signature is unknown trust` / `key could not be looked up`: the key was not added or `--lsign-key` was not run. Re-check the fingerprint.
- `failed retrieving file ... 404`: the channel URL or `$arch` is wrong, or the repo has not been published yet.
- `unable to satisfy dependency`: run a full `pacman -Syu` first; ElTo targets current Arch, not partial upgrades.
- Black screen after login: choose the recovery session; check `~/.local/state/elto-session.log`.

## Polkit password dialog

The package does not change `polkit-agent-helper-1`. VM-verified (Arch VM, L2, run by the implementer): the ElTo password dialog authenticates with the helper at both 0755 and 4755; on a booted Arch system the stock mode is 4755 anyway (systemd-tmpfiles sets it at boot and after package transactions). The user must be in group `wheel` (the ElTo installer does this); otherwise the dialog asks for root's password, which is usually locked.

## Compatibility

Target: x86_64, current Arch, Wayland, Core 2 Duo / Intel G45 class hardware, 8 GB RAM. **No package has been run on real hardware.** `elto-session` still pulls `plasma-workspace` (60 MB) through `plasma-integration`; `plasma-desktop` and the other settings modules only come with `elto-settings`/`elto`. See DEPENDENCIES.md. The package version of the stack is only as proven as the VM runs listed in VERIFICATION.md.

## Known limitations

- Package CI proves build, install, upgrade, downgrade and removal in a container. It does not boot the session.
- Real hardware and an install-from-package session boot are not verified.
- The ISO is not yet built from these packages. `session/install.sh` (ISO) does not install `elto-doctor`; the package does.
- Plymouth activation is manual: `sudo plymouth-set-default-theme -R elto` after adding the `plymouth` hook to `mkinitcpio.conf` and `splash` to your kernel arguments.
- Stable cannot be built until the first release pins `_stable_ver` and `_stable_commit` (see RELEASE.md).
