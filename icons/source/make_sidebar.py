#!/usr/bin/env python3
"""Rebuild the Trail sidebar icons: python3 make_sidebar.py --out out_sidebar
Needs Pillow. Writes png/<key>-<size>.png (16,20,24,32,48) and scalable/<key>.svg."""
import argparse, base64, io, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "scripts"))
import appicons13 as A
SIZES = (16, 20, 24, 32, 48)
TAGNAMES = ["red", "orange", "yellow", "green", "blue", "purple"]
def items():
    for k, _n, f in A.ICONS:
        yield k, f
    for nm, col in zip(TAGNAMES, A.TAGS):
        yield "tag-" + nm, (lambda S, c=col: A.tag(S, c))
def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--out", default=os.path.join(HERE, "out_sidebar"))
    a = ap.parse_args()
    os.makedirs(os.path.join(a.out, "png"), exist_ok=True); os.makedirs(os.path.join(a.out, "scalable"), exist_ok=True)
    n = 0
    for k, f in items():
        for s in SIZES:
            f(s).save(os.path.join(a.out, "png", f"{k}-{s}.png")); n += 1
        buf = io.BytesIO(); f(512).save(buf, "PNG"); b = base64.b64encode(buf.getvalue()).decode()
        open(os.path.join(a.out, "scalable", k + ".svg"), "w").write(
            '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="64" height="64" viewBox="0 0 64 64">\n'
            f'  <title>ElTo Trail {k}</title>\n  <image width="64" height="64" xlink:href="data:image/png;base64,{b}"/>\n</svg>\n')
    print(n, "pngs +", len(list(items())), "svgs ->", a.out)
if __name__ == "__main__": main()
