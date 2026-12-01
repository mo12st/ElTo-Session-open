# ElTo effects tiers — schema and mapping (hardware compatibility track)

The probe (`elto-hwprobe`) picks a tier per device; the Theme engine and
session apply it. The user can always override it; nothing here is hidden.

## Files and values

`~/.config/elto/hardware.json` (written by elto-hwprobe at session start):

```json
{
  "detectedTier": "minimal",
  "effectiveTier": "minimal",
  "reason": "intel gen<=5 (incl. G45/GMA 4500): GL2-class",
  "driver": "i915", "pciId": "8086:2e42", "renderer": "",
  "softwareRendering": false, "ramMB": 4096, "cores": 2, "override": ""
}
```

User override: `"effectsTier": "minimal|reduced|full"` inside `options` in
`~/.config/elto/theme.json`. It wins over detection. A Customize toggle later
("Effects: Auto / Full / Reduced / Minimal", Auto = detected) writes this key.

Session: elto-session exports `ELTO_FX_TIER` (minimal | reduced | full) before
KWin and Quickshell start. Safe-graphics paths (`elto.safe=1` kernel arg,
`ELTO_SAFE=1` SDDM entry) force `minimal`.

## Tier rules (implemented in elto-hwprobe, tested in tests/)

| Signal | Tier |
|---|---|
| No DRM driver bound / framebuffer only | minimal |
| Software GL renderer (llvmpipe/softpipe/swrast) | minimal |
| Intel i915 gen <= 5 (GMA 950/3100/3150/4500 incl. G45, Ironlake) | minimal |
| Server/BMC chips (AST, Matrox G200) | minimal |
| Single-core CPU | minimal |
| Intel gen 6-7 (Sandy/Ivy Bridge) | reduced |
| pre-GCN radeon, nouveau, virtual GPUs (virtio/qxl/bochs/vmwgfx) | reduced |
| full tier but RAM < 3.5 GB | reduced |
| amdgpu, nvidia proprietary, Intel gen 8+ | full |
| Anything unknown | reduced (safe middle) |

## What each tier means for the shell (mapping for the implementer)

| Effect | minimal | reduced | full |
|---|---|---|---|
| Window/panel animations ("motion") | off | soft | soft |
| Real-time blur (dock, drawer) | off | off | on |
| Glass/translucency | off | on | on |
| Shadows (shape.shadow*) | off (alpha 0) | half blur/offset | as themed |
| Wallpaper transitions | cut | fade | themed |
| KWin env | KWIN_FORCE_SW_CURSOR=1 | - | - |

Graceful-failure note (project principle): every effect must be removable
without breaking essential desktop function — the tier switch only ever
changes presentation, never behavior.
