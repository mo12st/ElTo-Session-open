# Verification status

Each level is separate. "Built" never implies "works". Environment for every CI row: GitHub Actions `ubuntu-24.04` runner, `docker run --privileged archlinux:latest` (fresh Arch container per run, packages built as an unprivileged user with `makepkg -sCf --nocheck`; not devtools' makechrootpkg). Run of record: `pkg-ci` run 46933859903 on branch `pkg/channels` (fix5, ~2 min), https://github.com/mo12st/ElTo-Session-open/actions/runs/46933859903

| Claim | Level | Command / evidence | Result |
|---|---|---|---|
| All three packages build (`elto-session`, `elto`, `elto-plymouth`), two pkgrels (0 and 1) | **Built (container)** | `packaging/scripts/ci-container.sh` -> `makepkg` | version `2026.12.0.r<count>.g<sha>`, artifact `elto-testing-packages` |
| namcap | informational | `namcap` on each package | QML-module and shell warnings only; the python/wayland errors from the first run were fixed by adding depends |
| Static package checks (session entries and Exec targets, polkit exec paths, D-Bus Exec, no `/usr/local/bin`, no identity files, no setuid/world-writable) | **Clean container** | `packaging/scripts/check-package.sh` | all ok |
| Clean install, `pacman -Qk`, identity files untouched, optional deps not forced | **Clean container** | `packaging/scripts/install-test.sh` | pass |
| Upgrade (pkgrel 0 -> 1), local edit of a `backup` file kept, downgrade via `pacman -U` | **Clean container** | same | pass |
| Failed upgrades: random-bytes file and missing file rejected, installed system intact | **Clean container** | same | pass |
| Removal: session files gone, edited config kept as `.pacsave`, user data in `$HOME` kept, identity untouched | **Clean container** | same | pass |
| Package file list equals what `session/install.sh` installs (except the allowlist) | **Clean container** | `packaging/scripts/drift-check.sh` | passed, 1485 install.sh paths vs 1479 packaged |
| ElTo polkit dialog works without a setuid change by the package (helper 0755 and 4755) | **VM (L2)** | implementer rigs set25/set26 on a booted Arch VM | pass; user must be in `wheel` |
| `elto-session` alone does not pull plasma-desktop/baloo/powerdevil/firefox; `elto` adds settings, no Firefox | **to be shown by pkg-ci** (assertions added, not yet run) | `install-test.sh` step 1a/1b | |
| Session starts from a package-installed system | **NOT verified** | follow-up: run the qemu rig on an image installed from these packages | |
| Real hardware (Intel G45, Core 2 Duo, HDD/SATA SSD) | **NOT verified** | | |
| Signed repository, `pacman-key` trust flow, HTTPS hosting on Pages | **NOT implemented/published** | `elto-repo` does not exist | |
| Testing publish workflow (signing + push) | **Implemented, never run** | needs a throwaway key and a test repo to dry-run | |
| Stable build workflow, signing script | **Implemented, never run** | needs the first release pin | |
| Installing on a non-fresh Arch system with other desktops | **NOT verified** | | |

## Publishing gates (maintainer's decision, 2026-12-02)

Nothing is published, no repository is announced and no stable release is cut until ALL of these are done and recorded in this file:

1. [ ] Session-from-package VM test passes (install the packages on a clean Arch VM with sddm, boot to the ElTo session, screenshot, remove, screenshot the greeter). Rig: set29.
2. [ ] ISO UEFI install test passes.
3. [ ] ISO btrfs rollback test passes.
4. [ ] ISO zram test passes (and the 1.5 GB RAM install, which passed in an earlier run, stays green).
5. [ ] Real hardware test on the Intel G45 machine (install, boot to session, update, remove).
6. [ ] Maintainer review of draft PR #160 and of DEPENDENCIES.md open decisions.

PR #160 stays Draft until the maintainer has reviewed these results.
