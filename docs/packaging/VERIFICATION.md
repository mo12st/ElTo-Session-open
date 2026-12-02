# Verification status

Last updated when this branch was authored. Each level is separate; "built" never implies "works".

| Claim | Level | Evidence |
|---|---|---|
| `common.sh` stages a full package tree from the real source (1218 files, 35 MB) | **run locally, no Arch** | `elto_package_session` run on a copy of `run/set7` d57516e with a stub windowlist binary, bash 5 |
| `check-package.sh` passes on that staged tree (session entries, Exec targets, polkit exec paths, no `/usr/local/bin`, no identity files, no setuid) | **run locally, no Arch** | 0 FAIL |
| Workflow YAML parses | run locally | PyYAML |
| `makepkg` builds all three packages | **NOT yet run** | needs `pkg-ci` |
| namcap output | not yet run | |
| Install, upgrade, downgrade, failed upgrade, removal, config preservation in a clean container | **NOT yet run** | `install-test.sh` in `pkg-ci` |
| Drift between `session/install.sh` and the package | **NOT yet run** | `drift-check.sh` in `pkg-ci`; the allowlist is a first guess |
| ElTo polkit dialog works without any setuid change by the package (helper 0755 and 4755) | **VM (L2)** | implementer rigs set25/set26 on a booted Arch VM; user must be in `wheel` |
| Session starts from a package-installed system (VM) | **NOT verified** | follow-up: reuse the qemu rig on an image installed from the packages |
| Real hardware (G45, Core 2 Duo) | **NOT verified** | |
| Signed repository, user trust flow, Pages hosting | **NOT implemented/published** | repo `elto-repo` does not exist yet |

When `pkg-ci` has run, replace the "NOT yet run" rows with the run URL, the command and the result.
