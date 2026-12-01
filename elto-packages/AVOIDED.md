# ElTo packages: avoided on purpose

ElTo's architecture is KWin + Quickshell with **no Plasma Shell** (repo
README). The packages below are excluded because they install the Plasma
Shell itself, depend on it, or duplicate what the ElTo shell already does.
Dependency facts below come from the live Arch package metadata
(archlinux.org package API), checked 2026-11-27, Plasma 6.8.3.

## Rule: plasma-workspace is installed but never started (provisional, reversible)

The ISO does install `plasma-workspace`. The chain is `plasma-integration` (lists/10-session) -> `xdg-desktop-portal-kde`
-> `plasma-workspace` (all verified at Plasma 6.8.3 on 2026-12-01). Dropping `plasma-integration` would leave KDE apps
unthemed, so the rule is "installed, never started": the ElTo session never launches `plasmashell`, the user unit
`plasma-plasmashell.service` is masked, and Plasma session entries and autostarts are removed. `session/check-no-plasmashell.sh`
(`elto-check-no-plasmashell` on the image) proves it in a logged-in session. Do not "fix" this by removing plasma-integration or
by adding plasma-workspace to the avoided list again without the owner's decision. Status: a project call, not yet confirmed by the owner.

## Pulls in Plasma Shell (plasma-workspace / plasmashell)

| Package | Why avoided |
|---|---|
| `plasma` (group) / `plasma-meta` | The full Plasma desktop, including `plasma-workspace` (ships `/usr/bin/plasmashell`), `plasma-desktop`, krunner, baloo, Discover. Contradicts the core architecture. |
| `plasma-workspace` | The Plasma Shell itself. Only pulled in transitively here; never installed directly. |
| `plasma-desktop` | Plasma desktop shell settings/applets; part of the Plasma desktop, not of ElTo. |
| `xdg-desktop-portal-kde` | Hard-depends on `plasma-workspace` (verified). Replaced by `xdg-desktop-portal` + `xdg-desktop-portal-gtk`. Cost: no KDE screen-sharing / remote-desktop portal. If screen sharing becomes a requirement, this trade-off needs the owner's decision, not a silent dependency change. |
| `plasma-nm` | Network applet; depends on `plasma-workspace`. ElTo has its own Network widget (`Quickshell.Networking`). |
| `powerdevil` | Power management daemon; depends on `plasma-workspace`. Brightness on real hardware: `brightnessctl` (optional line in 20-services). |
| `discover` | Plasma software center; Plasma-tied UI, out of scope. Package management stays `pacman`. |
| `kscreen` (the Plasma KCM host claim) | CORRECTION (2026-12-01): an earlier row here said kscreen "pulls Plasma KCMs" and was avoided. That was wrong. kscreen depends on libkscreen, libplasma (library), kcmutils, plasma5support and layer-shell-qt - no `plasma-workspace` - and is now in `20-services` backing the settings Display page. `kcmutils` is a library, not the System Settings shell. |
| `xkeyboard-config` | Not a package problem: it is a hard dependency of `libxkbcommon`, so keyboard-layout data is already on the ISO. Verified 2026-12-01 against the repo metadata; no explicit entry needed. |

## Duplicates an ElTo shell function

| Package | Why avoided |
|---|---|
| `bluedevil` | Plasma Bluetooth applet (depends on `libplasma`; its UI is plasmoids for Plasma Shell). ElTo has its own Bluetooth widget on `Quickshell.Bluetooth` + `bluez`. |
| `plasma-pa` | Plasma volume applet. ElTo has its own Volume widget on `Quickshell.Services.Pipewire`. |
| `network-manager-applet` | GTK tray applet; duplicates the Network widget. |
| `klipper` (the KDE clipboard manager) | In Plasma 6, Klipper is not a standalone package; it ships **inside `plasma-workspace`** (the Plasma Shell), so it cannot be installed here. Caution: the Arch package literally named `klipper` is unrelated 3D-printer firmware (218 MB installed, pulls python-can) - a real trap for anyone following the plan by name. Owner decision 2026-12-01 for the Win+V slot: `cliphist` + `wl-clipboard` as the backend with an ElTo-styled Quickshell popup as the picker. `copyq` was the alternative (+19.2 MiB) and was rejected: it is a separate clipboard app with its own look, which does not fit the unified ElTo surface. |

## Kept despite the plasma-* name (verified clean)

These sound like Plasma but do **not** depend on `plasma-workspace` or
`libplasma`, and are in the VM-proven boot lists:

- `plasma-integration` (Qt platform theme, needed for `QT_QPA_PLATFORMTHEME=kde`)
- `plasma5support` (KF6 compatibility engines; exact consumer untraced, see 10-session)
- `plasma-wayland-protocols` (build-time protocol XML only)

`kscreenlocker` depends on the `libplasma` **library** but not on
`plasma-workspace`; it never starts plasmashell and is the lock backend the
ElTo lock QML plugs into.

## Other deliberate exclusions

- **Proprietary NVIDIA driver (`nvidia`)**: free-packages-only rule. `mesa`
  covers Intel/AMD/virtio. Real NVIDIA hardware support is an owner decision.
- **Flatpak/Snap**: not part of the current milestone.
- **`cups` (printing)**: out of the current scope; can be added later without
  touching the session.
