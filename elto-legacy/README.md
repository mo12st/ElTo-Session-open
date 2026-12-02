# Legacy Hardware Mode

Probes RAM, CPU threads, rotational disks and the GPU (PCI id and kernel driver) from /proc and /sys, then picks a tier.

| Tier | Trigger (any) | What changes |
| --- | --- | --- |
| normal | default | nothing |
| reduced | 2 or more weak signals (RAM < 3 GB, <= 2 CPU threads, HDD) | KWin blur, fades, animations, translucency off; baloo off |
| legacy | old Intel GMA (965/G33/G45/GM45/945) or no GPU driver with any weak signal, or RAM < 1.5 GB | as reduced, XRender backend, and the session hands over to the existing `elto-i3` X11 session |

Overrides: boot arg `elto.legacy=1` (force), `elto.nolegacy=1` or `~/.config/elto/no-legacy-mode` (off), env `ELTO_TIER_FORCE`.
Tools: `elto-hwprobe --json` shows what was detected and why.

Reuses: Arch kernel/Mesa, KWin config keys, i3 and picom already in `session/elto-i3`. No new daemons. Optional Arch packages: `zram-generator` (RAM < 3 GB), `xf86-video-intel` is NOT needed (modesetting driver).

## Verification
- L1: `tests/run.sh` feeds fake /proc and /sys trees (5 cases pass). Not a VM or hardware run.
- L2: not done. L3: not done. Never run on a real Core 2 Duo G45.
- UNVERIFIED: PCI id list vs real G45 boards, KWin key names on current Plasma, i3 session speed on G45, whether Plasma still ships a KWin X11 session.
