"""ElTo app icons v9 - Settings, Calculator, Store, Files get a new direction.

Each of these four moves off the previous attempt:
  settings    three sliders instead of toggles (v7) or a gear (v6)
  calculator  a calculator face with a screen and keys, not the v7 x / column
  store       a price tag instead of the bag (v8) or the A (v6)
  files       two stacked documents instead of the folder (v6)

Everything else is v8 as it was. The plates are drawn here in the ElTo
palette; nothing in this file comes from Apple. Where a plate or a glyph
comes from WhiteSur (GPL-3.0, vinceliuice) it says so.
"""
import os
from io import BytesIO

import cairosvg
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import appicons6 as A6
import appicons8 as A8

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = "/downloads/logo/fonts"

APPS = A6.APPS


def _lerp(a, b, t):
    return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))


def plate(top, bot, S, radius=0.205, inset=0.03):
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    g = Image.new("RGBA", (S, S))
    gd = ImageDraw.Draw(g)
    for y in range(S):
        gd.line([(0, y), (S, y)], fill=_lerp(top, bot, y / (S - 1)) + (255,))
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(
        [int(S * inset), int(S * inset), int(S * (1 - inset)), int(S * (1 - inset))],
        radius=int(S * radius), fill=255)
    im.paste(g, (0, 0), m)

    sheen = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    sd = ImageDraw.Draw(sheen)
    for y in range(int(S * 0.45)):
        sd.line([(0, y), (S, y)], fill=(255, 255, 255, int(44 * (1 - y / (S * 0.45)))))
    sheen.putalpha(Image.composite(sheen.split()[-1], Image.new("L", (S, S), 0), m))
    im.alpha_composite(sheen)

    rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(
        [int(S * 0.012), int(S * 0.012), int(S * 0.988), int(S * 0.988)],
        radius=int(S * 0.20), outline=(255, 255, 255, 100),
        width=max(1, int(S * 0.006)))
    im.alpha_composite(rim)
    return im


def _shadow(layer, S, blur=0.013, alpha=0.26, dy=0.0):
    sh = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    sh.putalpha(layer.split()[-1]
                .filter(ImageFilter.GaussianBlur(S * blur))
                .point(lambda v: int(v * alpha)))
    return sh, (0, int(S * dy))


def clip_to_plate(im, S):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(
        [int(S * 0.010), int(S * 0.010), int(S * 0.990), int(S * 0.990)],
        radius=int(S * 0.202), fill=255)
    out = im.copy()
    out.putalpha(Image.composite(im.split()[-1], Image.new("L", (S, S), 0), m))
    return out


# ---------------------------------------------------------------- files
def files_docs(size):
    S = size
    base = plate((0x96, 0xCB, 0xE7), (0x4A, 0x8E, 0xBA), S)
    SS = 4
    W = S * SS
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    def sheet(angle, cx, cy, w, h, fill, lines):
        pad = int(W * 0.05)
        cw, ch = int(w), int(h)
        c = Image.new("RGBA", (cw + 2 * pad, ch + 2 * pad), (0, 0, 0, 0))
        d = ImageDraw.Draw(c)
        rad = int(W * 0.022)
        d.rounded_rectangle([pad, pad, pad + cw, pad + ch], radius=rad, fill=fill)
        # folded corner (top right)
        f = int(W * 0.075)
        d.polygon([(pad + cw - f, pad), (pad + cw, pad + f), (pad + cw - f, pad + f)],
                  fill=(0xDC, 0xE5, 0xEA, 255))
        if lines:
            ly = pad + int(ch * 0.34)
            lh = int(W * 0.020)
            for i, (frac, col) in enumerate(lines):
                d.rounded_rectangle([pad + int(cw * 0.13), ly,
                                     pad + int(cw * 0.13) + int(cw * frac), ly + lh],
                                    radius=lh // 2, fill=col)
                ly += lh + int(W * 0.030)
        c = c.rotate(angle, resample=Image.BICUBIC, expand=False)
        shd, off = _shadow(c, S, 0.012, 0.22, 0.0)
        layer.alpha_composite(shd, (int(cx - c.width / 2), int(cy - c.height / 2)))
        layer.alpha_composite(c, (int(cx - c.width / 2), int(cy - c.height / 2)))

    sheet(-9, W * 0.435, W * 0.455, W * 0.395, W * 0.475,
          (0xEC, 0xF2, 0xF6, 255), None)
    sheet(6, W * 0.565, W * 0.555, W * 0.415, W * 0.495, (255, 255, 255, 255),
          [(0.62, (0x35, 0x6B, 0x8C, 255)), (0.46, (0xB6, 0xC7, 0xD1, 255)),
           (0.55, (0xB6, 0xC7, 0xD1, 255))])

    out = base.copy()
    out.alpha_composite(layer.resize((S, S), Image.LANCZOS))
    return clip_to_plate(out, S)


# ---------------------------------------------------------------- settings
def settings_sliders(size):
    S = size
    base = plate((0x6E, 0x83, 0x91), (0x33, 0x40, 0x49), S)
    SS = 4
    W = S * SS
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    x0, x1 = int(W * 0.215), int(W * 0.785)
    th = int(W * 0.052)
    knobs = [(0.335, 0.395), (0.545, 0.615), (0.725, 0.475)]
    for yf, kx in knobs:
        cy = int(W * yf)
        d.rounded_rectangle([x0, cy - th // 2, x1, cy + th // 2],
                            radius=th // 2, fill=(255, 255, 255, 48))
        kxp = int(x0 + (x1 - x0) * kx)
        d.rounded_rectangle([x0, cy - th // 2, kxp, cy + th // 2],
                            radius=th // 2, fill=(0x3F, 0xA8, 0xBE, 255))
        kr = int(W * 0.058)
        sh = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse([kxp - kr, cy - kr + int(W * 0.012),
                                    kxp + kr, cy + kr + int(W * 0.012)],
                                   fill=(0, 0, 0, 90))
        sh = sh.filter(ImageFilter.GaussianBlur(W * 0.008))
        layer.alpha_composite(sh)
        d.ellipse([kxp - kr, cy - kr, kxp + kr, cy + kr], fill=(255, 255, 255, 255))

    out = base.copy()
    out.alpha_composite(layer.resize((S, S), Image.LANCZOS))
    return clip_to_plate(out, S)


# ---------------------------------------------------------------- calculator
def calculator_face(size):
    S = size
    base = plate((0x6B, 0x9E, 0xBE), (0x33, 0x63, 0x83), S)
    SS = 4
    W = S * SS
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    bx0, bx1 = int(W * 0.255), int(W * 0.745)
    by0, by1 = int(W * 0.225), int(W * 0.775)
    rad = int(W * 0.055)
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=rad, fill=(252, 253, 253, 255))

    # screen
    sx0, sx1 = bx0 + int(W * 0.045), bx1 - int(W * 0.045)
    sy0, sy1 = by0 + int(W * 0.045), by0 + int(W * 0.155)
    d.rounded_rectangle([sx0, sy0, sx1, sy1], radius=int(W * 0.022),
                        fill=(0x25, 0x32, 0x3B, 255))
    fnt = ImageFont.truetype(os.path.join(FONTS, "IBMPlexSans-Medium.ttf"),
                             int(W * 0.062))
    d.text((sx1 - int(W * 0.030), (sy0 + sy1) // 2 - int(W * 0.006)), "128",
           font=fnt, fill=(0x53, 0xC6, 0xDC, 255), anchor="rm")

    # keys 3 x 3
    kr = int(W * 0.030)
    gx0, gx1 = bx0 + int(W * 0.075), bx1 - int(W * 0.075)
    gy0, gy1 = sy1 + int(W * 0.075), by1 - int(W * 0.065)
    for r in range(3):
        for c in range(3):
            cx = gx0 + (gx1 - gx0) * c / 2
            cy = gy0 + (gy1 - gy0) * r / 2
            col = (0x35, 0x6B, 0x8C, 255) if (r == 2 and c == 2) else (0xCF, 0xD8, 0xDD, 255)
            d.ellipse([cx - kr, cy - kr, cx + kr, cy + kr], fill=col)

    small = layer.resize((S, S), Image.LANCZOS)
    shd, off = _shadow(small, S, 0.014, 0.26, 0.012)
    out = base.copy()
    out.alpha_composite(shd, off)
    out.alpha_composite(small)
    return clip_to_plate(out, S)


# ---------------------------------------------------------------- store
def store_tag(size):
    S = size
    base = plate((0x4B, 0xC6, 0x8A), (0x2B, 0x93, 0x63), S)
    SS = 4
    W = S * SS
    cw, ch = int(W * 0.475), int(W * 0.300)
    pad = int(W * 0.09)
    tag = Image.new("RGBA", (cw + 2 * pad, ch + 2 * pad), (0, 0, 0, 0))
    d = ImageDraw.Draw(tag)
    rad = int(W * 0.026)
    cut = int(ch * 0.36)
    x0, y0, x1, y1 = pad, pad, pad + cw, pad + ch
    d.polygon([(x0, y0 + cut), (x0 + cut, y0), (x1 - rad, y0)],
              fill=(255, 255, 255, 255))
    d.rounded_rectangle([x0 + cut, y0, x1, y1], radius=rad, fill=(255, 255, 255, 255))
    d.rectangle([x0 + cut, y0, x1 - rad, y1], fill=(255, 255, 255, 255))
    d.polygon([(x0, y0 + cut), (x0 + cut, y0), (x0 + cut, y0 + cut)],
              fill=(255, 255, 255, 255))
    hr = int(W * 0.030)
    hx, hy = x0 + int(cut * 0.62), y0 + int(cut * 0.62)
    hole = Image.new("L", tag.size, 0)
    ImageDraw.Draw(hole).ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=255)
    a = tag.split()[-1]
    tag.putalpha(Image.composite(Image.new("L", tag.size, 0), a, hole))
    d = ImageDraw.Draw(tag)
    lh = int(W * 0.030)
    lx = hx + hr + int(W * 0.050)
    d.rounded_rectangle([lx, y0 + ch // 2 - lh // 2, lx + int(W * 0.185),
                         y0 + ch // 2 + lh // 2], radius=lh // 2,
                        fill=(0x35, 0x6B, 0x8C, 255))
    tag = tag.rotate(-32, resample=Image.BICUBIC, expand=False)
    full = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    full.alpha_composite(tag, (int((W - tag.width) / 2), int((W - tag.height) / 2)))
    small = full.resize((S, S), Image.LANCZOS)
    shd, off = _shadow(small, S, 0.013, 0.26, 0.010)
    out = base.copy()
    out.alpha_composite(shd, off)
    out.alpha_composite(small)
    return clip_to_plate(out, S)


_cache = {}


def icon(key, size):
    k = (key, size)
    if k in _cache:
        return _cache[k]
    fn = {"files": files_docs, "settings": settings_sliders,
          "calculator": calculator_face, "store": store_tag}.get(key)
    im = fn(size) if fn else A8.icon(key, size)
    _cache[k] = im
    return im


def render(key, size, dark=False):
    return icon(key, size)


def write_sizes(sizes=(1024, 512, 256, 128, 64, 32, 16)):
    out = os.path.join(HERE, "v9", "png")
    os.makedirs(out, exist_ok=True)
    n = 0
    for key, _ in APPS:
        for s in sizes:
            icon(key, s).save(os.path.join(out, f"{key}-{s}.png"))
            n += 1
    print("wrote", n, "pngs")


if __name__ == "__main__":
    write_sizes()
