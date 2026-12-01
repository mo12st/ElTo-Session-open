#!/usr/bin/env python3
"""Regenerate the thirteen ElTo app icons from the sources in this folder.

    python3 make_all.py            -> out/png/<key>-<size>.png, out/scalable/<key>.svg
    python3 make_all.py --out DIR  -> same, under DIR

Needs: python3, Pillow, cairosvg.
"""
import argparse
import base64
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
UP = os.path.join(HERE, "upstream")
sys.path.insert(0, os.path.join(HERE, "scripts"))

import appicons6 as A6
import appicons7 as A7          # imported by appicons8; its own art is not in the final set
import appicons8 as A8
import appicons9 as A9
import appicons10 as A10

SIZES = (1024, 512, 256, 128, 64, 32, 16)

# Which upstream WhiteSur file feeds which icon. Everything else is drawn in
# scripts/appicons9.py (files, store, settings, calculator) or
# scripts/appicons10.py (themes), or drawn on top of a WhiteSur plate in
# scripts/appicons8.py (browser, photos).
UPSTREAM = {
    "browser":  ("src", "web-browser.svg"),
    "photos":   ("alternative", "eog.svg"),
    "editor":   ("alternative", "accessories-text-editor.svg"),
    "mail":     ("alternative", "internet-mail.svg"),
    "music":    ("src", "gnome-music.svg"),
    "calendar": ("src", "calendar.svg"),
    "terminal": ("src", "terminal.svg"),
}

A6.SOURCE = {k: (os.path.join(UP, d), f) for k, (d, f) in UPSTREAM.items()}
A8.PICKS["camera"] = ("cheese.svg", os.path.join(UP, "alternative"),
                      [((150, 210), -14)], 0.90, 0.97)
A9.FONTS = os.path.join(HERE, "fonts")

KEYS = [k for k, _ in A6.APPS] + ["themes"]


def icon(key, size):
    return A10.themes("windows", size) if key == "themes" else A9.icon(key, size)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(HERE, "out"))
    args = ap.parse_args()
    png_dir = os.path.join(args.out, "png")
    svg_dir = os.path.join(args.out, "scalable")
    os.makedirs(png_dir, exist_ok=True)
    os.makedirs(svg_dir, exist_ok=True)

    for key in KEYS:
        for s in SIZES:
            icon(key, s).save(os.path.join(png_dir, f"{key}-{s}.png"))
        b64 = base64.b64encode(open(os.path.join(png_dir, f"{key}-1024.png"), "rb").read()).decode()
        with open(os.path.join(svg_dir, f"{key}.svg"), "w") as fh:
            fh.write(
                '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
                'width="64" height="64" viewBox="0 0 64 64">\n'
                f'  <title>ElTo {key}</title>\n'
                f'  <image width="64" height="64" xlink:href="data:image/png;base64,{b64}"/>\n'
                '</svg>\n')
        print("built", key)
    print(f"\n{len(KEYS)} icons x {len(SIZES)} sizes -> {args.out}")


if __name__ == "__main__":
    main()
