# aurorae/ElToClassic (CONCEPT / SPIKE, not a design)

UNVERIFIED until the VM run. Aurorae SVG window decoration: ElTo-colored titlebar (cream, deep green frame, rounded top corners)
with pill buttons. Buttons are yellow (minimize), green (maximize/restore) and blue (close).

Colors live in ../../palette/elto-palette.json only. Change it, then run `python3 palette/gen.py`
to regenerate the SVGs and the title text colors in ElToClassicrc. Do not edit the SVGs by hand.

Install: copy this folder to ~/.local/share/aurorae/themes/ElToClassic, then pick it in
System Settings > Window Decorations (kcm_kwindecoration), Aurorae section. Screenshot it.

Own SVGs, no third-party assets. Layout values are first guesses and may need tuning in the VM.

## Corner radius follows the world (L0, UNVERIFIED in KWin)

The checked-in decoration.svg keeps the 10 px corners (the stand-alone look). When `elto-world apply` generates a world's theme from this shared template, it rebuilds decoration.svg so the outer corner radius is `shape.radiusWindow + 10` (the app sits inset by the 10 px border, so the ring is concentric with the app), capped at 40, and square for radiusWindow 0. Per-world templates (`aurorae.template: assets/...`) are left alone. Risk: the corner cells are now as wide as the radius (up to 40 px) while the rc borders stay 10. If KWin's Aurorae derives the frame margins from the corner elements instead of the rc, the frame gets thicker in rounded worlds.
