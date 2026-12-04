# Runtime dependency audit

Question from the maintainer: do not pull heavy KDE components just because they are the default; find what an ElTo session truly needs. Evidence below is from the repository source (branch `run/set7`) and the live Arch package metadata (https://archlinux.org/packages/extra/x86_64/<pkg>/json/, Plasma 6.8.3, read 2026-12-02). Anything not proven in a VM is marked.

## What the session code actually uses

| Need | Evidence in source | Package |
|---|---|---|
| Compositor, window decorations | `session/elto-session` starts `kwin_wayland`; `aurorae` themes | `kwin`, `aurorae` |
| Shell, panel, dock, launcher, notifications, polkit dialog | all `panel-widgets/*.qml`; imports are only `QtQuick*`, `Quickshell*`, `QtMultimedia`, `Qt.labs.folderlistmodel` | `quickshell`, `qt6-declarative`, `qt6-multimedia` |
| Lock screen | `lock/LockScreen.qml`, plugged into kscreenlocker via `plasmashellrc` | `kscreenlocker` (depends on the libplasma library, not plasma-workspace) |
| Shell commands from the lock greeter | `lock/Exec.qml`: `import org.kde.plasma.plasma5support` (the only `org.kde.*` import in all ElTo QML) | `plasma5support` (resolves the earlier "consumer untraced" note) |
| Qt platform theme | `session/elto-session` exports `QT_QPA_PLATFORMTHEME=kde` | `plasma-integration` |
| Polkit auth agent | ElTo ships its own dialog (`Quickshell.Services.Polkit`); `elto-session` also starts `/usr/lib/polkit-kde-authentication-agent-1` only `[ -x ... ]` | `polkit-kde-agent` is optional in the code (kept by the lists, 0.3 MB) |
| Settings pages | `elto-control/Nav.qml` runs `kcmshell6 --list` once; a page whose module is missing is disabled, and if `kcmshell6` fails every kcm page is disabled (`onExited: ... listed = true`) | the 35-settings list |

## Findings

1. **`plasma-workspace` (60.5 MB) is pulled by the session core itself, not only by the settings list.** `plasma-integration 6.8.3-2` depends on `xdg-desktop-portal-kde`, which depends on `plasma-workspace` (package JSON). `session/install.sh` already says so ("plasma-workspace is installed (dependency chain of plasma-integration)"). `elto-packages/AVOIDED.md` and the 10-session list say the opposite ("verified clean 2026-11-27"). That statement is wrong against current metadata and should be corrected by the project; I did not edit those files. Dropping `plasma-workspace` therefore means dropping `plasma-integration` and the `kde` platform theme. That is a UI decision with a risk (Trail, Control and KDE apps may look or behave differently) that only a VM test can answer. **Not verified, not done.**
2. **`plasma-desktop` (43.9 MB) is heavier than its use.** It supplies only `kcm_mouse`, `kcm_touchpad`, `kcm_keyboard`, and it depends on `baloo` (file indexer), `powerdevil`, `plasma-activities-stats`, `krunner`, `plasma-workspace`, `kscreenlocker`, `systemsettings`. `powerdevil` and `baloo` are things `elto-packages/AVOIDED.md` says ElTo avoids (power daemon, and an indexer that is expensive on HDDs). Whether `baloo_file`/`powerdevil` actually start in the ElTo session is **not verified**; that is a VM check (`pgrep baloo_file powerdevil` after login with elto-settings installed).
3. **The keyboard page matters for Arabic users** (layout switching), so `plasma-desktop` cannot simply be dropped without a replacement (for example setting layouts through KWin's `kxkbrc` from ElTo's own page). That is a product change, not packaging.
4. Sizes (installed): plasma-workspace 60.5 MB, plasma-desktop 43.9, plasma-nm 14.8, kinfocenter 3.5, kscreen 3.8, plasma-pa 2.6, bluedevil 2.8, print-manager 3.1, systemsettings 1.3, kscreenlocker 1.2, polkit-kde-agent 0.3 (package JSON, not including their own dependencies).

## What changed in the packages (implemented in this patch)

| | before | now |
|---|---|---|
| `elto-session` depends | lists 10, 20, 30, **35** | lists 10, 20, 30 (+ python, wayland) |
| `elto-settings` | n/a | new meta package: lists 35-settings (systemsettings, plasma-workspace, plasma-desktop, kscreen, plasma-pa, plasma-nm, bluedevil, print-manager, kinfocenter, rsync) |
| `elto` meta | session + all of 40-apps | session + `elto-settings` + 40-apps **without Firefox**; Firefox is an optdepend |
| Control System pages | always installed | present only with `elto-settings`; without it the pages are disabled (behaviour of `Nav.qml`, VM-verified in run 46569073632 only for the installed case) |

Effect today: because of finding 1, `elto-session` alone still resolves to `plasma-workspace` through `plasma-integration`. It no longer pulls `plasma-desktop`, `baloo`, `powerdevil`, `plasma-nm`, `kscreen`, `plasma-pa`, `bluedevil`, `print-manager`, `kinfocenter`, `firefox`. `install-test.sh` asserts this on every CI run and prints the resulting package count and the exact `Required By` of `plasma-workspace` as evidence.

## Open decisions (maintainer)

- Drop `plasma-integration` from the base to remove `plasma-workspace`? Needs a VM run of the session without it (looks, dialogs, icons, QML styles). Until then it stays.
- Replace `kcm_keyboard`/`kcm_mouse`/`kcm_touchpad` (plasma-desktop) with ElTo-native pages? Product work.
- Firefox as an installer choice: the pacman side is done (optional). A choice screen belongs in the Calamares installer, and the ISO package list (`40-apps`) still contains Firefox. Not changed.
- Fix `AVOIDED.md` and the 10-session list text, which contradict current package metadata.
