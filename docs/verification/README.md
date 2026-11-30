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

The Calamares installer work has completed BIOS QEMU installation, installed-disk boot and password login. The latest completed boot run is [46449644579](https://github.com/mo12st/ElTo-Session-open/actions/runs/46449644579). Its polkit cleanup check lacked permissions, so it is not evidence that the installer rule was removed. A corrected cleanup test is required before merging the installer work.

UEFI installation, physical hardware, manual partitioning, encryption and swap are not verified by those BIOS tests. Actions artifacts have short retention; the run page may outlive downloadable files.

## Recording a test

Record the commit, environment, exact path exercised, result and limits. Attach real screenshots for visual checks. Report failed or incomplete checks as such; a green workflow is insufficient if its test failed open.
