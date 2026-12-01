"""ElTo app icons v8 - Store, Browser, Photos, Camera redesigned.

v7 kept everything else. These four move further from the Apple/WhiteSur
silhouettes:
  store    - open shopping bag (WhiteSur alternative softwarecenter)
  browser  - a browser window, not a compass and not a globe
  photos   - a stack of two photo prints instead of the mountain card
  camera   - a single lens instead of the Apple-style camera body

Base plates and the bag/lens artwork come from WhiteSur Icon Theme
(GPL-3.0, (c) vinceliuice and contributors). The window and the photo stack
are drawn here. Modified artwork stays GPL-3.0.
"""
import os
from io import BytesIO

import cairosvg
from PIL import Image, ImageDraw, ImageFilter

import appicons6 as A6
import appicons7 as A7

HERE = os.path.dirname(os.path.abspath(__file__))
CAND = os.path.join(HERE, "v8", "cand")
ALT = A6.ALT

APPS = A6.APPS

# key -> (file, dir, bands, sat, val)
PICKS = {
    "camera": ("alt_cheese.svg", CAND, [((150, 210), -14)], 0.90, 0.97),
}


def _lerp(a, b, t):
    return tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))


def _render_svg(path, size):
    png = cairosvg.svg2png(url=path, output_width=size, output_height=size)
    return Image.open(BytesIO(png)).convert("RGBA")


def flat_plate(base, S):
    """Keep the WhiteSur rounded shape, replace the interior with a clean
    vertical gradient plus the usual sheen and rim light."""
    top = base.getpixel((int(S * 0.30), int(S * 0.10)))
    bot = base.getpixel((int(S * 0.30), int(S * 0.90)))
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
    return plate, top, bot


def _drop(im, S, blur=0.016, alpha=0.32, dy=0.014):
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sh.putalpha(im.split()[-1]
                .filter(ImageFilter.GaussianBlur(S * blur))
                .point(lambda v: int(v * alpha)))
    return sh, (0, int(S * dy))


def browser_window(size):
    S = size
    plate, top, bot = flat_plate(A6.icon("browser", S), S)
    SS = 4
    W = S * SS
    card = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    x0, y0, x1, y1 = int(W * 0.20), int(W * 0.235), int(W * 0.80), int(W * 0.765)
    rad = int(W * 0.055)
    bar = int(W * 0.105)
    d.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=(252, 253, 253, 255))
    # title bar
    d.rounded_rectangle([x0, y0, x1, y0 + bar + rad // 2], radius=rad,
                        fill=(0xDC, 0xE5, 0xE9, 255))
    d.rectangle([x0, y0 + bar, x1, y0 + bar + rad // 2], fill=(0xDC, 0xE5, 0xE9, 255))
    # dots
    r = int(W * 0.019)
    cy = y0 + bar // 2
    for i, col in enumerate([(0x2C, 0x8F, 0xA8, 255), (0x8C, 0x9B, 0xA4, 255),
                             (0xB9, 0xC4, 0xCA, 255)]):
        cx = x0 + int(W * 0.045) + i * int(W * 0.055)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
    # address pill
    px0 = x0 + int(W * 0.045) + 3 * int(W * 0.055) + int(W * 0.02)
    px1 = x1 - int(W * 0.045)
    ph = int(W * 0.038)
    d.rounded_rectangle([px0, cy - ph // 2, px1, cy + ph // 2],
                        radius=ph // 2, fill=(255, 255, 255, 245),
                        outline=(0xC3, 0xD2, 0xD8, 200), width=max(1, int(W * 0.004)))
    # page: soft teal wash + two text lines
    d.rounded_rectangle([x0 + int(W * 0.045), y0 + bar + int(W * 0.05),
                         x1 - int(W * 0.045), y1 - int(W * 0.05)],
                        radius=int(rad * 0.5), fill=(240, 246, 248, 255))
    lh = int(W * 0.028)
    ly = y0 + bar + int(W * 0.095)
    for i, wfrac in enumerate([0.52, 0.38]):
        d.rounded_rectangle([x0 + int(W * 0.075), ly,
                             x0 + int(W * 0.075) + int((x1 - x0) * wfrac), ly + lh],
                            radius=lh // 2,
                            fill=(0x35, 0x6B, 0x8C, 220) if i == 0 else (0xAF, 0xC4, 0xCC, 255))
        ly += lh + int(W * 0.022)

    small = card.resize((S, S), Image.LANCZOS)
    sh, off = _drop(small, S, 0.014, 0.30, 0.012)
    out = plate.copy()
    out.alpha_composite(sh, off)
    out.alpha_composite(small)
    return out


def photo_stack(size):
    """Two photo prints, slightly fanned, in the ElTo palette."""
    S = size
    plate, top, bot = flat_plate(A6.icon("photos", S), S)
    SS = 4
    W = S * SS
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))

    def scene(w, h, sky, sun, hills):
        sc = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sc)
        for y in range(h):
            sd.line([(0, y), (w, y)], fill=_lerp(sky[0], sky[1], y / max(1, h - 1)) + (255,))
        sr = int(h * 0.105)
        sd.ellipse([int(w * 0.64) - sr, int(h * 0.235) - sr,
                    int(w * 0.64) + sr, int(h * 0.235) + sr], fill=sun + (255,))
        sd.pieslice([int(-w * 0.10), int(h * 0.60), int(w * 0.72), int(h * 1.55)],
                    start=180, end=360, fill=hills[0] + (255,))
        sd.pieslice([int(w * 0.42), int(h * 0.72), int(w * 1.12), int(h * 1.66)],
                    start=180, end=360, fill=hills[1] + (255,))
        return sc

    def print_card(angle, cx, cy, w, h, sky, sun, hills):
        pad = int(W * 0.05)
        cw, ch = int(w), int(h)
        c = Image.new("RGBA", (cw + 2 * pad, ch + 2 * pad), (0, 0, 0, 0))
        d = ImageDraw.Draw(c)
        rad = int(W * 0.032)
        d.rounded_rectangle([pad, pad, pad + cw, pad + ch], radius=rad,
                            fill=(255, 255, 255, 255))
        inset = int(W * 0.019)
        sw, shh = cw - 2 * inset, ch - 2 * inset
        sc = scene(sw, shh, sky, sun, hills)
        mask = Image.new("L", (sw, shh), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw, shh],
                                               radius=int(rad * 0.55), fill=255)
        c.paste(sc, (pad + inset, pad + inset), mask)
        c = c.rotate(angle, resample=Image.BICUBIC, expand=False)
        shd, _ = _drop(c, S, 0.013, 0.24, 0.0)
        layer.alpha_composite(shd, (int(cx - c.width / 2), int(cy - c.height / 2)))
        layer.alpha_composite(c, (int(cx - c.width / 2), int(cy - c.height / 2)))

    print_card(-9, W * 0.405, W * 0.425, W * 0.415, W * 0.415,
               ((0xC7, 0xDD, 0xE6), (0xEE, 0xE3, 0xD2)),
               (0xF0, 0xD9, 0xB4), ((0x8F, 0xB2, 0xC1), (0x7C, 0xA2, 0xB2)))
    print_card(7, W * 0.585, W * 0.585, W * 0.455, W * 0.455,
               ((0xD5, 0xE7, 0xEC), (0xF2, 0xE2, 0xC8)),
               (0xE9, 0xC0, 0x8C), ((0x35, 0x6B, 0x8C), (0x4E, 0x8B, 0xA8)))

    small = layer.resize((S, S), Image.LANCZOS)
    out = plate.copy()
    out.alpha_composite(small)
    return out


def cool(im, r=0.965, g=0.985, b=1.045):
    px = im.convert("RGBA")
    ch = px.split()
    ch = [ch[0].point(lambda v: min(255, int(v * r))),
          ch[1].point(lambda v: min(255, int(v * g))),
          ch[2].point(lambda v: min(255, int(v * b))),
          ch[3]]
    return Image.merge("RGBA", ch)


def store_bag(size):
    """A shopping bag: white body, ElTo teal handle."""
    S = size
    plate, top, bot = flat_plate(A6.icon("store", S), S)
    SS = 4
    W = S * SS
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    bx0, bx1 = int(W * 0.255), int(W * 0.745)
    by0, by1 = int(W * 0.415), int(W * 0.775)
    rad = int(W * 0.055)
    # handle first (behind the body)
    hw = int(W * 0.030)
    hy = by0
    d.arc([int(W * 0.375), int(W * 0.245), int(W * 0.625), int(W * 0.545)],
          start=180, end=360, fill=(0x2E, 0x62, 0x80, 255), width=hw)
    # bag body
    body = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle([bx0, by0, bx1, by1], radius=rad, fill=(255, 255, 255, 255))
    grad = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    for y in range(by0, by1):
        t = (y - by0) / max(1, (by1 - by0))
        c = _lerp((255, 255, 255), (0xE6, 0xEC, 0xEE), t)
        gd.line([(bx0, y), (bx1, y)], fill=c + (255,))
    m = Image.new("L", (W, W), 0)
    ImageDraw.Draw(m).rounded_rectangle([bx0, by0, bx1, by1], radius=rad, fill=255)
    body.paste(grad, (0, 0), m)
    # soft inner shadow at the top of the bag
    sh = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([bx0, by0, bx1, by0 + int(W * 0.05)],
                                         radius=rad, fill=(0x9F, 0xB2, 0xB9, 70))
    sh = sh.filter(ImageFilter.GaussianBlur(W * 0.006))
    body.alpha_composite(sh)
    body.putalpha(Image.composite(body.split()[-1], Image.new("L", (W, W), 0), m))

    small_body = body.resize((S, S), Image.LANCZOS)
    shd, off = _drop(small_body, S, 0.014, 0.26, 0.012)
    out = plate.copy()
    out.alpha_composite(shd, off)
    out.alpha_composite(layer.resize((S, S), Image.LANCZOS))   # handle
    out.alpha_composite(small_body)
    return out


_cache = {}


def icon(key, size):
    k = (key, size)
    if k in _cache:
        return _cache[k]
    if key == "browser":
        im = browser_window(size)
    elif key == "store":
        im = store_bag(size)
    elif key == "photos":
        im = photo_stack(size)
    elif key in PICKS:
        f, d, bands, sat, val = PICKS[key]
        im = cool(A6.tint_bands(_render_svg(os.path.join(d, f), size), bands, sat, val))
    else:
        im = A7.icon(key, size)
    _cache[k] = im
    return im


def render(key, size, dark=False):
    return icon(key, size)


def write_sizes(sizes=(1024, 512, 256, 128, 64, 32, 16)):
    out = os.path.join(HERE, "v8", "png")
    os.makedirs(out, exist_ok=True)
    n = 0
    for key, _ in APPS:
        for s in sizes:
            icon(key, s).save(os.path.join(out, f"{key}-{s}.png"))
            n += 1
    print("wrote", n, "pngs")


if __name__ == "__main__":
    write_sizes()
