# ElTo hardware compatibility track

Two deliverables, both **proposals for the implementer to integrate** — this
track owns no files outside `elto-hwcompat/`.

## 1. G45 safe-graphics installer path (his real-machine install blocker)

What exists today: the live ISO already has "ElTo live (safe graphics)" boot
entries (syslinux + GRUB) passing `elto.safe=1`, and `session/elto-session`
honors it with llvmpipe (correctly avoiding `nomodeset`, which would leave
KWin with no display device).

What is missing — the installed system. After Calamares finishes, the machine
boots plain GRUB into a plain SDDM with one session: if the G45 path fails or
is unusable there is no way back except a TTY. This PR adds three layers:

- `patches/elto-safe.desktop` → new file `session/elto-safe.desktop`,
  installed to `/usr/share/wayland-sessions/`. An "ElTo (safe graphics)" entry
  in the SDDM session picker on the installed system. Works regardless of
  bootloader. Sets `ELTO_SAFE=1`.
- `patches/grub-09_elto_safe` → new file for the ISO profile at
  `airootfs/etc/grub.d/09_elto_safe` (Calamares runs grub-mkconfig; the
  installed system's GRUB menu gains an "ElTo (safe graphics)" entry with
  `elto.safe=1` and, deliberately, the **fallback** initramfs). Belt-and-braces
  rescue below the display manager. Follow-up noted inside: kernel-name line
  follows the stock kernel; if linux-elto ships, update it.
- `patches/session-elto-session.patch` → teaches `session/elto-session` the
  `ELTO_SAFE=1` env (same effect as the kernel arg) plus the detection hook
  below.

## 2. Hardware capability detection (graceful degradation on any device)

- `elto-hwprobe` — POSIX sh, no new dependencies (works from `/sys` + `/proc`;
  glxinfo used only if already installed). Detects GPU driver + PCI ID, RAM,
  cores; picks `minimal | reduced | full`; writes
  `~/.config/elto/hardware.json`; prints the tier. A user-set `effectsTier`
  in `theme.json` always wins.
- `effects-tiers.md` — the tier schema, the rules table, and the exact
  per-effect mapping the Theme engine should apply (motion, blur, glass,
  shadows, transitions, software cursor on minimal).
- Session integration in the same `session-elto-session.patch`: exports
  `ELTO_FX_TIER` before KWin/Quickshell start; safe boots force `minimal`;
  minimal also sets `KWIN_FORCE_SW_CURSOR=1` (old-GPU cursor corruption).

G45-specific outcome: his Core 2 Duo + G45 machine boots the normal entry,
i915/KMS stays on (llvmpipe would crawl on that CPU), the probe detects
`8086:2e42` → tier minimal → no blur, no animations, no shadows, software
cursor. If i915 itself fails to bring up the session, he picks "ElTo (safe
graphics)" at SDDM or GRUB and gets llvmpipe.

## Verification (honest)

- **Functionally tested in sandbox**: `tests/run-tests.sh` builds synthetic
  `/sys`+`/proc` fixtures and runs the real probe — 11/11 pass (G45→minimal,
  amdgpu→full, no-GPU→minimal, modern-iGPU+2GB→reduced, Sandy Bridge→reduced,
  virtio VM→reduced, user override wins, Haswell→reduced, Ironlake→minimal, unknown i915→full, unreadable PCI ID→reduced).
- **Shell-syntax checked**: patched elto-session, grub.d script, probe
  (`bash -n` / `sh -n` clean).
- **NOT tested**: on the G45 machine itself, in the VM, inside a real KWin
  session, or in a built ISO. PCI ID tables are from the kernel's i915 driver
  data but the live detection path needs the VM (implementer) and his machine.

## Integration notes for the implementer

1. Apply `patches/session-elto-session.patch` to `session/`.
2. Add `patches/elto-safe.desktop` as `session/elto-safe.desktop`; in
   `session/install.sh` install it to `/usr/share/wayland-sessions/`.
3. Copy `patches/grub-09_elto_safe` into the ISO profile
   (`iso-clean` build → `airootfs/etc/grub.d/09_elto_safe`, mode 0755).
4. Install `elto-hwprobe` to `/opt/elto-session/hwcompat/elto-hwprobe` (the
   patch looks for `$ROOT/hwcompat/elto-hwprobe`).
5. Theme engine: consume `ELTO_FX_TIER` per `effects-tiers.md`; the QML wiring
   is yours. Missing tier ⇒ behave as `reduced`.
6. Suggested VM proof: boot the ISO in QEMU (virtio-gpu → expect `reduced`),
   then boot with `elto.safe=1` (expect `minimal` + llvmpipe), and check
   `~/.config/elto/hardware.json` contents.
