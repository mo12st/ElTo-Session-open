"""ElTo app icons v7 - v6 set kept as-is, three icons redesigned.

v6 was accepted for nine apps. The three changed here:
  browser    - the compass is gone; a drawn globe on the same tinted teal plate
  calculator - WhiteSur "alternative" keypad (big x and / keys + accent column)
               instead of the macOS-style dark keypad
  settings   - two switches instead of a gear

Artwork: WhiteSur Icon Theme (GPL-3.0, (c) vinceliuice and contributors).
The globe is drawn here with PIL on top of the WhiteSur plate. Modified
artwork stays GPL-3.0.
"""
import os
from io import BytesIO

import cairosvg
from PIL import Image, ImageDraw, ImageFilter

import appicons6 as A6

HERE = os.path.dirname(os.path.abspath(__file__))
CAND = os.path.join(HERE, "v7", "cand")

APPS = A6.APPS

# the three that change: file, hue bands -> ElTo accent, sat, val
CAND_SOURCE = {
    # big x and / keys, accent column -> steel-teal
    "calculator": ("ws_alt_calc.svg", [((195, 240), -16)], 0.88, 0.92),
    # two switches, on-switch -> ElTo teal
    "settings": ("ws_tweak.svg", [((200, 240), -27)], 0.92, 0.93),
}


def _tint(im, deg, sat, val):
    return A6.tint(im, deg, sat, val)


def _render_svg(path, size):
    png = cairosvg.svg2png(url=path, output_width=size, output_height=size)
    return Image.open(BytesIO(png)).convert("RGBA")


def _lerp(a, b, t):
    return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))


def browser_globe(size):
    """Flat the WhiteSur compass plate, then draw a globe on it."""
    S = size
    base = A6.icon("browser", S)
    top = base.getpixel((int(S * 0.30), int(S * 0.10)))
    bot = base.getpixel((int(S * 0.30), int(S * 0.90)))

    # plate: keep the rounded shape, replace the interior with a clean gradient
    grad = Image.new("RGBA", (S, S))
    gd = ImageDraw.Draw(grad)
    for y in range(S):
        gd.line([(0, y), (S, y)], fill=_lerp(top, bot, y / (S - 1)) + (255,))
    inner = Image.new("L", (S, S), 0)
    ImageDraw.Draw(inner).rounded_rectangle(
        [int(S * 0.03), int(S * 0.03), int(S * 0.97), int(S * 0.97)],
        radius=int(S * 0.205), fill=255)
    plate = base.copy()
    plate.paste(grad, (0, 0), inner)

    sheen = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    sd = ImageDraw.Draw(sheen)
    for y in range(int(S * 0.45)):
        sd.line([(0, y), (S, y)], fill=(255, 255, 255, int(46 * (1 - y / (S * 0.45)))))
    plate.alpha_composite(sheen)

    rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(
        [int(S * 0.012), int(S * 0.012), int(S * 0.988), int(S * 0.988)],
        radius=int(S * 0.20), outline=(255, 255, 255, 110),
        width=max(1, int(S * 0.006)))
    plate.alpha_composite(rim)

    # globe, drawn at 4x and downsampled
    SS = 4
    big = Image.new("RGBA", (S * SS, S * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    cx = cy = S * SS / 2
    r = S * SS * 0.295
    light = _lerp(top, (255, 255, 255), 0.55)
    light2 = _lerp(bot, (255, 255, 255), 0.40)
    disc = Image.new("RGBA", (S * SS, S * SS))
    dd = ImageDraw.Draw(disc)
    for y in range(S * SS):
        dd.line([(0, y), (S * SS, y)],
                fill=_lerp(light, light2, y / (S * SS - 1)) + (255,))
    mask = Image.new("L", (S * SS, S * SS), 0)
    ImageDraw.Draw(mask).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    big.paste(disc, (0, 0), mask)

    lw = int(S * SS * 0.022)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 255, 255, 245), width=lw)
    d.ellipse([cx - r * 0.42, cy - r, cx + r * 0.42, cy + r],
              outline=(255, 255, 255, 245), width=lw)
    d.ellipse([cx - r * 0.78, cy - r, cx + r * 0.78, cy + r],
              outline=(255, 255, 255, 160), width=int(lw * 0.8))
    d.line([(cx - r, cy), (cx + r, cy)], fill=(255, 255, 255, 245), width=lw)

    globe = big.resize((S, S), Image.LANCZOS)
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    shadow.putalpha(globe.split()[-1]
                    .filter(ImageFilter.GaussianBlur(S * 0.018))
                    .point(lambda v: int(v * 0.30)))
    out = plate.copy()
    out.alpha_composite(shadow, (0, int(S * 0.014)))
    out.alpha_composite(globe)
    return out


_cache = {}


def icon(key, size):
    k = (key, size)
    if k in _cache:
        return _cache[k]
    if key == "browser":
        im = browser_globe(size)
    elif key in CAND_SOURCE:
        f, bands, sat, val = CAND_SOURCE[key]
        im = A6.tint_bands(_render_svg(os.path.join(CAND, f), size), bands, sat, val)
    else:
        im = A6.icon(key, size)
    _cache[k] = im
    return im


def render(key, size, dark=False):
    return icon(key, size)


def write_sizes(sizes=(1024, 512, 256, 128, 64, 32, 16)):
    out = os.path.join(HERE, "v7", "png")
    os.makedirs(out, exist_ok=True)
    n = 0
    for key, _ in APPS:
        for s in sizes:
            icon(key, s).save(os.path.join(out, f"{key}-{s}.png"))
            n += 1
    print("wrote", n, "pngs")


if __name__ == "__main__":
    write_sizes()
