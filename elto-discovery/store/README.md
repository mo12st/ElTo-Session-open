# ElTo Discovery (app store)

KDE Discover (Arch `extra` package `discover`, LGPL-2.0-or-later) with its
Flatpak backend only, launched through an ElTo desktop entry (name "ElTo Discovery",
snail icon `elto-logo`). No fork, no patches: the look comes from theme inheritance
(kdeglobals colors, the ElTo window decoration, fonts).

## Flathub subset (the rule)
Flathub is added with `--subset=verified_floss`: verified apps that are also
free/open-source. Nothing else is offered (no Steam, Discord, Spotify).

## Backend pinned to flatpak (the freeze fix)
Arch's `discover` package makes `packagekit-qt6`, `flatpak` and `fwupd`
optdepends. On ElTo only `flatpak` is installed, so the store has one content
backend. Stock `plasma-discover` still loads every backend it can, including the
KNS addons backend (store.kde.org, via attica/knewstuff), which has a 60-second
initialization watchdog upstream. On a slow or dead network that reads as a
frozen store that loads nothing. The launcher therefore runs
`plasma-discover --backends flatpak`, an upstream option
(`libdiscover/DiscoverBackendsFactory.cpp`), so only the Flatpak backend loads.

## Catalog preparation at login
`store-prepare.sh` (installed to `/opt/elto-session/store/`, autostart entry
`elto-store-prepare.desktop` in `/etc/xdg/autostart`) retries the Flathub remote
when the network is up (three tries, 20 s apart) and refreshes app metadata at
most once a day, outside the store UI. Install-time `install.sh` adds the remote
and prefetches metadata when the network is available. Log:
`~/.local/state/elto/store-prepare.log`.

## No PackageKit (decision)
PackageKit is not installed and not used. Arch's own `discover` package marks repo
management through PackageKit as "not recommended, use at your own risk". Native pacman
apps are installed through the Welcome apps step or the command line, not this store.
The older `elto-discovery/` PackageKit helper (parent directory, Phase 1 spike) is a
separate component. It is not installed or used by this store.

## Files
- `elto-discovery.desktop` launcher (backend pinned), `install.sh` (launcher, Flathub remote, metadata prefetch, login preparation; idempotent)
- `store-prepare.sh` + `elto-store-prepare.desktop` login catalog preparation
- `tests/test_store_prepare.py` (stubbed flatpak; run with python3 from this directory)
- packages: `elto-packages/lists/60-store.packages` (`discover`, `flatpak`), opt-in via `--with-store`

## Status
L1: launcher, installer and login preparation changed and tested against a stub
flatpak. No VM proof yet: the L2 protocol (cold-start timing stock vs pinned,
offline first run, `flatpak remotes`, journal check for the KNS timeout line) is
in the freeze investigation doc. Flatpak costs disk (runtimes, hundreds of MB).
Discover follows KDE Gear releases and upgrades through pacman. Not tested on
real hardware.
