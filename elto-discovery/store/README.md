# ElTo Discovery (app store)

KDE Discover (Arch `extra` package `discover`, LGPL-2.0-or-later) with its
Flatpak backend only, launched through an ElTo desktop entry (name "ElTo Discovery",
snail icon `elto-logo`). No fork, no patches: the look comes from theme inheritance
(kdeglobals colors, the ElTo window decoration, fonts).

## Flathub subset (the rule)
Flathub is added with `--subset=verified_floss`: verified apps that are also
free/open-source. Nothing else is offered (no Steam, Discord, Spotify).

## No PackageKit (decision)
PackageKit is not installed and not used. Arch's own `discover` package marks repo
management through PackageKit as "not recommended, use at your own risk". Native pacman
apps are installed through the Welcome apps step or the command line, not this store.
The older `elto-discovery/` PackageKit helper (parent directory, Phase 1 spike) is a
separate component. It is not installed or used by this store.

## Files
- `elto-discovery.desktop` launcher, `install.sh` (launcher + Flathub remote, idempotent)
- packages: `elto-packages/lists/60-store.packages` (`discover`, `flatpak`), opt-in via `--with-store`

## Status
L0 static plus L2 VM proof only when the VM pass is reported. Flatpak costs disk
(runtimes, hundreds of MB). Discover follows KDE Gear releases and upgrades through pacman.
Not tested on real hardware.
