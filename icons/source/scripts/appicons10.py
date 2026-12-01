"""ElTo app icons v10 - three directions for the Themes icon.

No palette, no download arrow, no bag/tag: those were rejected. Everything
here is drawn from scratch for ElTo; nothing comes from Apple or WhiteSur.

  brush    a paint brush trailing a two-tone swoosh
  windows  three stacked windows with a colour swatch strip
  sparkle  a window with a gold sparkle on its corner

The other twelve icons stay exactly as they were in v9.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

import appicons9 as A9

STEEL = (0x35, 0x6B, 0x8C)
TEAL = (0x2C, 0x8F, 0xA8)
GREEN = (0x4F, 0xBF, 0x8A)
ROSE = (0xD0, 0x8A, 0x9E)
SAND = (0xE8, 0xC7, 0x9A)
GOLD = (0xF2, 0xC0, 0x6B)

THEMES = ("brush", "windows", "sparkle")


def _shd(layer, S, alpha=0.30, blur=0.014, dy=0.012):
    s = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    s.putalpha(layer.split()[-1]
               .filter(ImageFilter.GaussianBlur(S * blur))
               .point(lambda v: int(v * alpha)))
    return s, (0, int(S * dy))


def _finish(base, layer, W, S):
    out = base.copy()
    out.alpha_composite(layer.resize((S, S), Image.LANCZOS))
    return A9.clip_to_plate(out, S)


def _bez(p0, p1, p2, p3, n=260):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append((u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0],
                    u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]))
    return out


def _stroke(d, pts, rmax, col, taper=(0.30, 0.24)):
    n = len(pts)
    a, b = taper
    for i, (x, y) in enumerate(pts):
        t = i / (n - 1)
        k = 1.0
        if t < a:
            k = 0.34 + 0.66 * (t / a)
        if t > 1 - b:
            k = 0.34 + 0.66 * ((1 - t) / b)
        r = rmax * k
        d.ellipse([x - r, y - r, x + r, y + r], fill=col + (255,))


def _brush(W, cx, cy, ang=-40, handle=0.315, hw=0.052, bristle=0.120):
    BL = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    bd = ImageDraw.Draw(BL)
    x0, x1 = cx - hw * W, cx + hw * W
    ytop, yfer = cy - handle * W, cy + W * 0.070
    bd.rounded_rectangle([x0, ytop, x1, yfer], radius=int(hw * W * 1.1), fill=(255, 255, 255, 255))
    bd.rounded_rectangle([x0 - W * 0.009, yfer - W * 0.062, x1 + W * 0.009, yfer],
                         radius=int(W * 0.015), fill=(0xD2, 0xDD, 0xE4, 255))
    bd.polygon([(x0 - W * 0.004, yfer), (x1 + W * 0.004, yfer),
                (x1 - W * 0.006, yfer + bristle * W * 0.75),
                (x0 + W * 0.006, yfer + bristle * W * 0.75)], fill=STEEL + (255,))
    bd.ellipse([x0 + W * 0.006, yfer + bristle * W * 0.45,
                x1 - W * 0.006, yfer + bristle * W * 1.02], fill=STEEL + (255,))
    return BL.rotate(ang, resample=Image.BICUBIC, center=(cx, cy))


# ---------------------------------------------------------------- brush
def themes_brush(size, top=(0x5A, 0x5F, 0xB0), bot=(0x2C, 0x2F, 0x6A)):
    S = size
    W = S * 4
    base = A9.plate(top, bot, S)
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    pts = _bez((W * 0.235, W * 0.720), (W * 0.120, W * 0.400),
               (W * 0.545, W * 0.205), (W * 0.775, W * 0.455))
    _stroke(d, pts, W * 0.062, TEAL)
    _stroke(d, pts[40:-40], W * 0.025, ROSE, (0.30, 0.30))
    B = _brush(W, W * 0.640, W * 0.470)
    sh, off = _shd(B, S)
    layer.alpha_composite(sh, off)
    layer.alpha_composite(B)
    return _finish(base, layer, W, S)


# ---------------------------------------------------------------- windows + swatches
def _window(W, w, h, rad, bar, alpha=255, dots=True):
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x0, y0 = W / 2 - w / 2, W / 2 - h / 2
    x1, y1 = x0 + w, y0 + h
    d.rounded_rectangle([x0, y0, x1, y1], radius=rad, fill=(255, 255, 255, 255))
    d.rounded_rectangle([x0, y0, x1, y0 + bar], radius=rad, fill=(0xE2, 0xEB, 0xF2, 255))
    d.rectangle([x0, y0 + bar * 0.55, x1, y0 + bar], fill=(0xE2, 0xEB, 0xF2, 255))
    if dots:
        r = bar * 0.155
        cy = y0 + bar * 0.5
        for i, col in enumerate((STEEL, TEAL, ROSE)):
            cx = x0 + bar * 0.42 + i * bar * 0.48
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col + (255,))
    d.line([(x0, y0 + bar), (x1, y0 + bar)], fill=(0xC6, 0xD3, 0xDD, 255),
           width=max(1, int(W * 0.004)))
    if alpha < 255:
        im.putalpha(im.split()[-1].point(lambda v: int(v * alpha / 255)))
    return im


def themes_windows(size, top=(0xB5, 0x62, 0x7E), bot=(0x66, 0x2A, 0x40)):
    S = size
    W = S * 4
    base = A9.plate(top, bot, S)
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    w, h = W * 0.555, W * 0.415
    rad, bar = int(W * 0.048), W * 0.092
    for dx, dy, a in [(W * 0.085, -W * 0.090, 155), (W * 0.043, -W * 0.045, 220)]:
        layer.alpha_composite(_window(W, w, h, rad, bar, a, False), (int(dx), int(dy)))
    card = _window(W, w, h, rad, bar)
    d = ImageDraw.Draw(card)
    x0, y0 = W / 2 - w / 2, W / 2 - h / 2
    y1 = y0 + h
    n = 4
    sw = w * 0.150
    gap = (w - 2 * w * 0.080 - n * sw) / (n - 1)
    sy = y1 - w * 0.205
    for i, col in enumerate((TEAL, GREEN, ROSE, SAND)):
        sx = x0 + w * 0.080 + i * (sw + gap)
        d.rounded_rectangle([sx, sy, sx + sw, sy + sw * 0.95],
                            radius=int(sw * 0.26), fill=col + (255,))
    sh, off = _shd(card, S)
    layer.alpha_composite(sh, off)
    layer.alpha_composite(card)
    return _finish(base, layer, W, S)


# ---------------------------------------------------------------- sparkle + window
def _sparkle(d, cx, cy, R, col, k=0.24):
    pts = []
    for i in range(8):
        ang = math.radians(-90 + i * 45)
        rr = R if i % 2 == 0 else R * k
        pts.append((cx + math.cos(ang) * rr, cy + math.sin(ang) * rr))
    d.polygon(pts, fill=col + (255,))


def themes_sparkle(size, top=(0x74, 0x66, 0xC2), bot=(0x33, 0x2C, 0x66)):
    S = size
    W = S * 4
    base = A9.plate(top, bot, S)
    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    card = _window(W, W * 0.535, W * 0.405, int(W * 0.048), W * 0.094)
    sh, off = _shd(card, S)
    layer.alpha_composite(sh, off)
    layer.alpha_composite(card, (-int(W * 0.050), int(W * 0.060)))
    d = ImageDraw.Draw(layer)
    _sparkle(d, W * 0.735, W * 0.300, W * 0.195, GOLD)
    _sparkle(d, W * 0.540, W * 0.180, W * 0.058, (255, 255, 255), 0.30)
    return _finish(base, layer, W, S)


_CACHE = {}
_DRAW = {"brush": themes_brush, "windows": themes_windows, "sparkle": themes_sparkle}


def themes(key, size):
    k = (key, size)
    if k not in _CACHE:
        _CACHE[k] = _DRAW[key](size)
    return _CACHE[k]


def write_sizes(key="windows", sizes=(1024, 512, 256, 128, 64, 32, 16)):
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "v10", "png")
    os.makedirs(out, exist_ok=True)
    for s in sizes:
        themes(key, s).save(os.path.join(out, f"themes-{key}-{s}.png"))
    print("wrote", len(sizes), "pngs for", key)
