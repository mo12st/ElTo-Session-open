#!/usr/bin/env python3
"""Generates the ElTo app icons (original art, SVG, 128x128). Run: python3 icons/apps/gen.py
Style: layered paper / aquarelle. A porcelain paper tile with soft wash blobs, then translucent
lapis and amber paper cut-outs with a small offset shadow. Palette: main (lapis), accent (amber),
paper, mist. A later step can pass a different (main, accent) pair per world."""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
LAPIS, AMBER, PORC, MIST, INK = "#3a5ba9", "#c07a2e", "#f3f6fb", "#c9d4ea", "#1b2a55"
OP = {"main": ".85", "accent": ".88", "light": ".62"}


def G(tag, geom, role, sw=0):
    return (tag, geom, role, sw)


def rays():
    out = []
    for i in range(7):
        a = math.pi + i * math.pi / 6
        out.append(G("path", 'd="M%.1f %.1fL%.1f %.1f"' % (50 + 27 * math.cos(a), 62 + 27 * math.sin(a),
                                                             50 + 38 * math.cos(a), 62 + 38 * math.sin(a)), "main", 6))
    return out


GLYPHS = {
    # Snail: big round shell, thick spiral, plump body, two tentacles with eye dots. Reads at 32px.
    "elto": [G("path", 'd="M12 80Q12 62 36 66L82 68Q96 70 92 82Q88 88 78 88L22 88Q12 88 12 80Z"', "accent"),
             G("circle", 'cx="46" cy="44" r="27"', "main"),
             G("path", 'd="M46 44m0-5a5 5 0 1 1-5 5a11 11 0 1 1 11 11a18 18 0 1 1-18-18"', "light", 5),
             G("path", 'd="M80 68L82 48M90 70L98 52"', "accent", 4.5),
             G("circle", 'cx="82" cy="46" r="4.5"', "accent"), G("circle", 'cx="98" cy="50" r="4.5"', "accent")],
    "trail": [G("path", 'd="M24 86C20 62 72 70 62 46C56 32 56 26 70 18"', "main", 7),
              G("path", 'd="M24 86C20 62 72 70 62 46C56 32 56 26 70 18"', "light", 2.5),
              G("circle", 'cx="74" cy="22" r="11"', "accent"), G("circle", 'cx="74" cy="22" r="4"', "light"),
              G("circle", 'cx="24" cy="86" r="6"', "main")],
    "trail-computer": [G("rect", 'x="16" y="20" width="68" height="46" rx="6"', "main"),
                       G("rect", 'x="23" y="27" width="54" height="32" rx="2"', "light"),
                       G("rect", 'x="43" y="66" width="14" height="8"', "main"),
                       G("rect", 'x="30" y="74" width="40" height="7" rx="3.5"', "accent")],
    "elto-control": [G("circle", 'cx="50" cy="50" r="31" stroke-dasharray="9.7 9.7"', "main", 11),
                     G("circle", 'cx="50" cy="50" r="24"', "main"), G("circle", 'cx="50" cy="50" r="10"', "accent")],
    "elto-customize": [G("path", 'd="M50 18C80 18 92 40 88 58C85 72 70 66 64 72C60 84 40 86 26 74C10 60 14 18 50 18Z"', "main"),
                       G("circle", 'cx="34" cy="42" r="6"', "accent"), G("circle", 'cx="52" cy="32" r="6"', "light"),
                       G("circle", 'cx="70" cy="42" r="6"', "accent"), G("circle", 'cx="30" cy="62" r="5"', "light")],
    "elto-welcome": [G("path", 'd="M30 62A20 20 0 0 1 70 62Z"', "accent")] + rays() +
                    [G("path", 'd="M14 72H86"', "main", 6), G("path", 'd="M28 84H72"', "light", 4)],
    "elto-worlds": [G("circle", 'cx="46" cy="52" r="32"', "main"), G("ellipse", 'cx="46" cy="52" rx="13" ry="32"', "light", 3),
                    G("path", 'd="M14 52H78M20 36Q46 44 72 36M20 68Q46 60 72 68"', "light", 3),
                    G("circle", 'cx="80" cy="22" r="9"', "accent")],
}


def paint(role, sw, pal):
    col = {"main": pal[0], "accent": pal[1], "light": "#ffffff"}[role]
    if sw:
        return 'fill="none" stroke="%s" stroke-opacity="%s" stroke-width="%s" stroke-linecap="round"' % (col, OP[role], sw)
    return 'fill="%s" fill-opacity="%s"' % (col, OP[role])


def icon(name, pal=(LAPIS, AMBER)):
    s = ('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">\n'
         '<g transform="scale(1.28)">\n'
         '<rect x="5" y="6" width="92" height="92" rx="20" fill="%s" fill-opacity=".12"/>\n'
         '<rect x="2" y="2" width="94" height="94" rx="20" fill="%s"/>\n'
         '<ellipse cx="28" cy="26" rx="24" ry="20" fill="%s" fill-opacity=".75"/>\n'
         '<ellipse cx="74" cy="74" rx="22" ry="18" fill="%s" fill-opacity=".18"/>\n'
         '<ellipse cx="68" cy="20" rx="22" ry="14" fill="%s" fill-opacity=".14"/>\n'
         % (INK, PORC, MIST, pal[1], pal[0]))
    gl = GLYPHS[name]
    s += '<g transform="translate(12 10) scale(.82)">\n<g transform="translate(2.2 3)" fill-opacity=".2" stroke-opacity=".2">\n'
    for t, geom, role, sw in gl:
        if role != "light":
            s += '<%s %s %s/>\n' % (t, geom, paint("main", sw, (INK, INK)).replace(' fill-opacity=".85"', '').replace(' stroke-opacity=".85"', ''))
    s += '</g>\n'
    for t, geom, role, sw in gl:
        s += '<%s %s %s/>\n' % (t, geom, paint(role, sw, pal))
    return s + '</g>\n</g>\n</svg>\n'


if __name__ == "__main__":
    for name in GLYPHS:
        with open(os.path.join(HERE, name + ".svg"), "w") as f:
            f.write(icon(name))
    print("wrote", len(GLYPHS), "icons")
