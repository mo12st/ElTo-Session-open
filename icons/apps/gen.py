#!/usr/bin/env python3
"""Generates the ElTo app icons (original art, SVG, 128x128). Run: python3 icons/apps/gen.py
Two accents only (lapis plate, amber detail) on porcelain, so a later step can recolor per world."""
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
LAPIS, AMBER, PORC, MIST = "#3a5ba9", "#c07a2e", "#f3f6fb", "#c9d4ea"


def svg(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">\n'
            '<rect x="6" y="6" width="116" height="116" rx="30" fill="%s"/>\n%s\n</svg>\n' % (LAPIS, body))


def shell(cx, cy, r, ink, spiral):
    """Round shell with a clean two-turn spiral."""
    pts = []
    for i in range(0, 61):
        t = i / 60.0
        ang = t * 4.0 * math.pi + math.pi * 0.2
        rad = r * (0.12 + 0.62 * t)
        pts.append("%.1f %.1f" % (cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
    return ('<circle cx="%d" cy="%d" r="%d" fill="%s"/>\n'
            '<path d="M%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"/>'
            % (cx, cy, r, ink, " L".join(pts), spiral, max(3.0, r * 0.16)))


ICONS = {}

ICONS["elto"] = svg(
    '<path d="M24 92 H88 Q104 92 104 76 V64" fill="none" stroke="%s" stroke-width="9" stroke-linecap="round"/>\n'
    '<path d="M98 64 L99 46 M108 64 L116 48" fill="none" stroke="%s" stroke-width="5" stroke-linecap="round"/>\n'
    '<circle cx="99" cy="44" r="5" fill="%s"/><circle cx="117" cy="46" r="5" fill="%s"/>\n%s'
    % (PORC, PORC, AMBER, AMBER, shell(54, 62, 28, PORC, LAPIS)))

ICONS["elto-control"] = svg(
    '<g stroke="%s" stroke-width="7" stroke-linecap="round"><path d="M28 40H100M28 64H100M28 88H100"/></g>\n'
    '<g fill="%s" stroke="%s" stroke-width="4"><circle cx="48" cy="40" r="10"/><circle cx="82" cy="64" r="10"/>'
    '<circle cx="58" cy="88" r="10"/></g>' % (PORC, AMBER, LAPIS))

ICONS["elto-customize"] = svg(
    '<path d="M64 22C64 22 34 56 34 78a30 30 0 0 0 60 0C94 56 64 22 64 22Z" fill="%s"/>\n%s'
    % (PORC, shell(64, 78, 17, AMBER, PORC)))

ICONS["trail"] = svg(
    '<path d="M22 44a8 8 0 0 1 8-8h22l10 10h36a8 8 0 0 1 8 8v40a8 8 0 0 1-8 8H30a8 8 0 0 1-8-8Z" fill="%s"/>\n'
    '<g fill="%s"><circle cx="38" cy="82" r="3.2"/><circle cx="50" cy="76" r="4.2"/><circle cx="63" cy="70" r="5.2"/>'
    '<circle cx="78" cy="68" r="6.4"/><circle cx="94" cy="72" r="7.6"/></g>' % (PORC, AMBER))

ICONS["trail-computer"] = svg(
    '<rect x="24" y="28" width="80" height="56" rx="9" fill="%s"/>\n<rect x="31" y="35" width="66" height="42" rx="4" fill="%s"/>\n'
    '<path d="M54 84h20l4 12H50Z" fill="%s"/>\n<rect x="38" y="96" width="52" height="8" rx="4" fill="%s"/>\n%s'
    % (PORC, MIST, PORC, PORC, shell(64, 56, 13, AMBER, MIST)))

ICONS["elto-welcome"] = svg(
    '<g stroke="%s" stroke-width="6" stroke-linecap="round"><path d="M64 24V32M36 36L42 42M92 36L86 42M24 60H32M104 60H96"/></g>\n'
    '<circle cx="64" cy="64" r="22" fill="%s"/>\n'
    '<path d="M16 108Q64 56 112 108Z" fill="%s"/>' % (PORC, AMBER, PORC))

ICONS["elto-worlds"] = svg(
    '<g fill="none" stroke="%s" stroke-width="7" stroke-linecap="round"><circle cx="62" cy="66" r="34"/>'
    '<ellipse cx="62" cy="66" rx="15" ry="34" stroke-width="5"/><path d="M28 66H96" stroke-width="5"/></g>\n'
    '<circle cx="98" cy="30" r="9" fill="%s"/>' % (PORC, AMBER))

ICONS["elto-windows"] = svg(
    '<rect x="22" y="30" width="84" height="68" rx="11" fill="%s"/>\n<path d="M22 52H106" stroke="%s" stroke-width="5"/>\n'
    '<circle cx="36" cy="41" r="4" fill="%s"/><circle cx="48" cy="41" r="4" fill="%s"/>\n'
    '<g fill="%s"><rect x="32" y="60" width="28" height="28" rx="4"/><rect x="68" y="60" width="28" height="28" rx="4" fill="%s"/></g>'
    % (PORC, LAPIS, AMBER, MIST, MIST, AMBER))

if __name__ == "__main__":
    for name, text in ICONS.items():
        with open(os.path.join(HERE, name + ".svg"), "w") as f:
            f.write(text)
    print("wrote", len(ICONS), "icons")
