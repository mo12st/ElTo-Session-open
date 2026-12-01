# Quiet Precision identity surfaces (lock, SDDM, KDE panels)
Level: L0 for QML (written, not run, no qmllint here). L1 for generated data files (color schemes and icon theme built by script, SVGs parse as XML, contrasts computed). Nothing proven in a VM or on hardware.
Tokens: themes/quiet-precision/tokens.json v0.9 (PR #155 branch), copied here as tokens.json.
Layout (drop into the repo):
- lock/LockScreen.qml, Exec.qml (unchanged), metadata.json (unchanged), assets/icons/*.svg (Lucide, ISC) -> replaces lock/ ; assets/Background.png and snail.png are no longer used by the new file, remove them if nothing else needs them
- sddm/elto-qp/ -> spike/sddm/elto-qp (new theme, next to elto-classic); switch with elto-core/defaults/sddm.conf.d/elto.conf Current=elto-qp (implementer's call; not changed here)
- kde/gen_qp_colors.py -> ElToQP.colors, ElToQPDark.colors; kde/gen_lucide_theme.py -> ElToLucide icon theme (149 mapped names, Inherits=breeze for the rest); kde/kdeglobals.qp; kde/apply-qp-kde.sh (data copy + kwriteconfig6, with --remove that restores previous values)
Install paths: install.sh and PKGBUILD currently copy lock/ and spike/sddm/elto-classic; add the elto-qp theme and the kde files. Lucide ISC license files are included.
