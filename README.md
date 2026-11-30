# ElTo

An independent desktop session built with Quickshell and KWin, with an Arch-based live ISO. ElTo uses its own shell rather than Plasma Shell.

ElTo is under development. VM evidence is not a promise of hardware compatibility. The installer work is tracked in [pull request #149](https://github.com/mo12st/ElTo-Session-open/pull/149); check its current state before relying on it.

## Start here

- [Repository map](docs/architecture/repository-map.md)
- [Development and checks](docs/development/README.md)
- [Verification levels and limits](docs/verification/README.md)
- [Contributing](CONTRIBUTING.md)

## Verified behavior

| Claim | Level | Proof |
| --- | --- | --- |
| BIOS VM installation, installed-disk boot and password login | L2 | [Run 46449644579](https://github.com/mo12st/ElTo-Session-open/actions/runs/46449644579) |
| Installed desktop opens the Welcome tour after login | L2 | Real capture below, from the same run |
| UEFI, physical hardware, manual partitioning, encryption and swap | Not yet verified | No claim of support from these tests |

![Installed ElTo desktop after password login, real BIOS QEMU capture](docs/verification/images/installed-desktop.png)

The screenshot shows the tested desktop state, not proof that every visible control works. Installer cleanup verification is still pending.

## Components

| Area | Paths |
| --- | --- |
| Session and shell | `session/`, `taskbar/`, `panel-widgets/`, `plugin/` |
| Identity and defaults | `elto-core/` |
| Settings and personalization | `elto-control/`, `elto-worlds/` |
| Files and apps | `elto-files/`, `elto-discovery/`, `welcome/` |
| Login, lock and boot art | `lock/`, `plymouth/`, `aurorae/` |
| Themes and assets | `themes/`, `theme/`, `icons/`, `wallpapers/`, `textures/` |
| ISO and packaging | `iso-clean/`, `packaging/`, `elto-packages/` |
| Test rigs | `spike/` |

Directory presence does not mean a component is enabled or verified. The ISO uses the stock Arch kernel. Kernel experiments and old compatibility work are not the supported ISO path.

## Safety

Install scripts change system files. Read them first and use a disposable VM. An installer can erase the selected disk. Do not test it against a disk containing data you need.

## License

Free software, GPL-3.0-or-later. Copyright (c) 2026 Mostafa Helal (mo12st), the original author of ElTo. See [LICENSE](LICENSE), [NOTICE](NOTICE) and [CREDITS.md](CREDITS.md).

Third-party code and assets keep their own licenses. See [THIRD-PARTY-LICENSES.md](THIRD-PARTY-LICENSES.md) and notices inside each component.

## Support

ElTo is free, and it stays free. If it saves you time and you would like to give something back, you can. It is optional and unlocks nothing.
