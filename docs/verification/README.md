# Verification

Use these labels consistently:

| Level | Meaning |
| --- | --- |
| L0 | Design or concept only |
| L1 | Local or sandbox checks |
| L2 | Tested in a VM, with the tested configuration stated |
| L3 | Tested on physical hardware, with the hardware stated |

A component can have evidence at different levels for different paths. Never promote an entire system because one screen rendered.

## Installer evidence

The Calamares installer completed BIOS QEMU installation, installed-disk boot and password login in [run 46461506878](https://github.com/mo12st/ElTo-Session-open/actions/runs/46461506878). Root-permission offline checks passed for removal of the live user, autologin setting, installer polkit rule and installer launchers. [PR #149](https://github.com/mo12st/ElTo-Session-open/pull/149) is merged.

## Classic desktop evidence

[Run 46476476791](https://github.com/mo12st/ElTo-Session-open/actions/runs/46476476791) compared the old and new Classic desktop in one BIOS VM. It showed the wallpaper, icon launcher, running indicators, active halo, grouped terminals with count, pinned Kate focus, hover name and launcher opening. Flow kept its text-task style. [PR #150](https://github.com/mo12st/ElTo-Session-open/pull/150) is merged. Thumbnail previews are not implemented. The minimal rig lacked Waybar, so Waybar activation is not verified. Tray readings were unavailable.

UEFI installation, physical hardware, manual partitioning, encryption and swap are not verified by those BIOS tests. Actions artifacts have short retention; the run page may outlive downloadable files.

## Recording a test

Record the commit, environment, exact path exercised, result and limits. Attach real screenshots for visual checks. Report failed or incomplete checks as such; a green workflow is insufficient if its test failed open.
