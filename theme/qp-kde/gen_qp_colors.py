#!/usr/bin/env python3
"""Build KDE color schemes ElToQP (light) and ElToQPDark from themes/quiet-precision/tokens.json. Stdlib only.
Data only: two .colors files. Run: python3 gen_qp_colors.py <tokens.json> <outdir>"""
import json, sys, os
T = json.load(open(sys.argv[1])); out = sys.argv[2]
# Tokens have no warning/success colors. KDE needs them (Neutral, Positive). Proposed additions, flagged in the report:
EXTRA = {"light": {"neutral": "#8A5F12", "positive": "#2F6F46", "onAccent": "#FFFFFF"},
         "dark":  {"neutral": "#D9B26A", "positive": "#8CC9A0", "onAccent": "#171B19"}}
def rgb(h): return ",".join(str(int(h[i:i+2], 16)) for i in (1, 3, 5))
def sec(name, bg, alt, fg, c, x):
    rows = [("BackgroundAlternate", alt), ("BackgroundNormal", bg), ("DecorationFocus", c["focus"]), ("DecorationHover", c["accentHover"]),
            ("ForegroundActive", c["accent"]), ("ForegroundInactive", c["textSecondary"]), ("ForegroundLink", c["accent"]),
            ("ForegroundNegative", c["danger"]), ("ForegroundNeutral", x["neutral"]), ("ForegroundNormal", fg),
            ("ForegroundPositive", x["positive"]), ("ForegroundVisited", c["textSecondary"])]
    return "[Colors:%s]\n" % name + "".join("%s=%s\n" % (k, rgb(v)) for k, v in rows) + "\n"
def build(mode, label, other):
    c, x = T[mode], EXTRA[mode]
    s = "[ColorEffects:Disabled]\nColor=%s\nColorAmount=0\nColorEffect=0\nContrastAmount=0.65\nContrastEffect=1\nIntensityAmount=0.1\nIntensityEffect=2\n\n" % rgb(c["surfaceSecondary"])
    s += "[ColorEffects:Inactive]\nChangeSelectionColor=true\nColor=%s\nColorAmount=0.025\nColorEffect=2\nContrastAmount=0.1\nContrastEffect=2\nEnable=false\nIntensityAmount=0\nIntensityEffect=0\n\n" % rgb(c["textSecondary"])
    s += sec("Button", c["surfaceSecondary"], c["surface"], c["textPrimary"], c, x)
    # Complementary = the opposite mode, so dark popups/panels work inside a light scheme (and the reverse)
    o = T[other]; ox = EXTRA[other]
    s += sec("Complementary", o["surface"], o["surfaceSecondary"], o["textPrimary"], o, ox)
    s += sec("Header", c["background"], c["surfaceSecondary"], c["textPrimary"], c, x)
    sel = sec("Selection", c["accent"], c["accentHover"], x["onAccent"], c, x).replace("ForegroundInactive=%s" % rgb(c["textSecondary"]), "ForegroundInactive=%s" % rgb(x["onAccent"]))
    s += sel
    s += sec("Tooltip", c["surface"], c["surfaceSecondary"], c["textPrimary"], c, x)
    s += sec("View", c["surface"], c["surfaceSecondary"], c["textPrimary"], c, x)
    s += sec("Window", c["background"], c["surfaceSecondary"], c["textPrimary"], c, x)
    s += "[General]\nColorScheme=%s\nName=%s\nshadeSortColumn=true\n\n[KDE]\ncontrast=2\n\n" % (label.replace(" ", ""), label)
    s += "[WM]\nactiveBackground=%s\nactiveBlend=%s\nactiveForeground=%s\ninactiveBackground=%s\ninactiveBlend=%s\ninactiveForeground=%s\n" % (
        rgb(c["surface"]), rgb(c["accent"]), rgb(c["textPrimary"]), rgb(c["background"]), rgb(c["textSecondary"]), rgb(c["textSecondary"]))
    return s
os.makedirs(out, exist_ok=True)
open(os.path.join(out, "ElToQP.colors"), "w").write(build("light", "ElToQP", "dark"))
open(os.path.join(out, "ElToQPDark.colors"), "w").write(build("dark", "ElToQPDark", "light"))
print("wrote ElToQP.colors and ElToQPDark.colors")
