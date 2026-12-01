"""ElTo app icons v6 - WhiteSur (GPL-3.0) artwork, re-picked and re-tinted.

The v5 set read as Apple lookalikes. v6:
  1. swaps the most Apple-identifiable glyphs for other WhiteSur drawings
     (folder instead of the Finder face, envelope without the @, photo card
     instead of the Loupe magnifier, pen nib, dark gear);
  2. re-tints every plate away from Apple's exact hues into the ElTo palette
     (steel blue, teal, muted rose, deep green) while keeping the lighting.
Modified artwork stays GPL-3.0, (c) vinceliuice / WhiteSur contributors.
"""
import os, sys
from io import BytesIO

import cairosvg
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
MAIN = os.path.join(HERE, "v5", "whitesur")
ALT = os.path.join(HERE, "v6", "alt")

APPS = [
    ("files", "الملفات"), ("browser", "المتصفح"), ("editor", "المحرر"),
    ("store", "المتجر"), ("mail", "البريد"), ("camera", "الكاميرا"),
    ("music", "الموسيقى"), ("photos", "الصور"), ("calendar", "التقويم"),
    ("terminal", "الطرفية"), ("settings", "الإعدادات"), ("calculator", "الحاسبة"),
]

# key -> (which set, filename)
SOURCE = {
    "files": (ALT, "files.svg"),
    "browser": (MAIN, "browser.svg"),
    "editor": (ALT, "editor.svg"),
    "store": (MAIN, "store.svg"),
    "mail": (ALT, "mail.svg"),
    "camera": (MAIN, "camera.svg"),
    "music": (MAIN, "music.svg"),
    "photos": (ALT, "photos.svg"),
    "calendar": (MAIN, "calendar.svg"),
    "terminal": (MAIN, "terminal.svg"),
    "settings": (ALT, "settings.svg"),
    "calculator": (MAIN, "calculator.svg"),
}

# key -> (hue degrees, saturation multiplier, value multiplier)
TINT = {
    "files":      (-8, 0.72, 0.96),
    "browser":    (-24, 0.80, 0.95),
    "editor":     (0, 1.00, 1.00),
    "store":      (-52, 0.85, 0.95),
    "mail":       (-14, 0.78, 0.97),
    "camera":     (0, 1.00, 1.00),
    "music":      (2, 0.64, 0.94),
    "photos":     (-34, 0.80, 0.96),
    "calendar":   (152, 0.90, 0.98),
    "terminal":   (0, 1.00, 1.00),
    "settings":   (0, 1.00, 1.00),
    "calculator": (-18, 0.90, 0.98),
}

_cache = {}


def _raw(key, size):
    d, f = SOURCE[key]
    png = cairosvg.svg2png(url=os.path.join(d, f), output_width=size, output_height=size)
    return Image.open(BytesIO(png)).convert("RGBA")


def tint_bands(im, bands, sat, val):
    """bands: list of ((lo, hi), delta) applied to hue inside the band."""
    rgb = im.convert("RGB")
    h, s, v = rgb.convert("HSV").split()
    px = h.load()
    w, hh = h.size
    conv = lambda d: int(round(d * 255.0 / 360.0)) % 256
    bands = [((conv(lo), conv(hi)), delta) for (lo, hi), delta in bands]
    for y in range(hh):
        for x in range(w):
            hv = px[x, y]
            for (lo, hi), delta in bands:
                inside = (lo <= hv <= hi) if lo <= hi else (hv >= lo or hv <= hi)
                if inside:
                    px[x, y] = (hv + int(round(delta * 255.0 / 360.0))) % 256
                    break
    if sat != 1.0:
        s = s.point(lambda x: max(0, min(255, int(x * sat))))
    if val != 1.0:
        v = v.point(lambda x: max(0, min(255, int(x * val))))
    out = Image.merge("HSV", (h, s, v)).convert("RGB")
    out.putalpha(im.split()[-1])
    return out


def tint(im, deg, sat, val):
    if deg == 0 and sat == 1.0 and val == 1.0:
        return im
    rgb = im.convert("RGB")
    h, s, v = rgb.convert("HSV").split()
    if deg:
        shift = int(round(deg * 255.0 / 360.0))
        h = h.point(lambda x: (x + shift) % 256)
    if sat != 1.0:
        s = s.point(lambda x: max(0, min(255, int(x * sat))))
    if val != 1.0:
        v = v.point(lambda x: max(0, min(255, int(x * val))))
    out = Image.merge("HSV", (h, s, v)).convert("RGB")
    out.putalpha(im.split()[-1])
    return out


BANDS = {
    # blue dial -> ElTo teal, red needle -> ElTo steel
    "browser": ([((196, 250), -26), ((325, 25), 205)], 0.85, 0.96),
}


def icon(key, size):
    k = (key, size)
    if k not in _cache:
        im = _raw(key, size)
        if key in BANDS:
            bands, sat, val = BANDS[key]
            _cache[k] = tint_bands(im, bands, sat, val)
        else:
            deg, sat, val = TINT[key]
            _cache[k] = tint(im, deg, sat, val)
    return _cache[k]


def render(key, size, dark=False):
    """dark just means 'shown on a dark surface'; the artwork is identical,
    which is how macOS and WhiteSur ship app icons."""
    return icon(key, size)


def write_sizes(sizes=(1024, 512, 256, 128, 64, 32, 16)):
    out = os.path.join(HERE, "v6", "png")
    os.makedirs(out, exist_ok=True)
    for key, _ in APPS:
        for s in sizes:
            icon(key, s).save(os.path.join(out, f"{key}-{s}.png"))
    print("wrote", len(APPS) * len(sizes), "pngs")


if __name__ == "__main__":
    write_sizes()
