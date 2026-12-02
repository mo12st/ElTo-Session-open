#!/usr/bin/env python3
"""Generates the ElTo wallpaper set: 8 original, procedural SVGs (light and dark for four world feels).
No photos, no copied art, no filters or blur (cheap to paint on old GPUs). 1920x1080 viewBox, slice-fit, so 1440x900 and 1920x1080 both fill.
Licence: GPL-3.0-or-later (same as ElTo). Run: python3 gen_elto_set.py"""
import math, random
W, H = 1920, 1080
def svg(body, bg):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" preserveAspectRatio="xMidYMid slice">'
            '%s</svg>\n' % (W, H, W, H, bg + body))
def grad(i, stops, vertical=True):
    s = ''.join('<stop offset="%s" stop-color="%s"/>' % (o, c) for o, c in stops)
    return '<defs><linearGradient id="%s" x1="0" y1="0" x2="%d" y2="%d">%s</linearGradient></defs>' % (i, 0 if vertical else 1, 1 if vertical else 0, s)
def hills(seed, base, amp, color, n=7):
    r = random.Random(seed); pts = []
    ph = [r.random() * 6.28 for _ in range(3)]
    for x in range(0, W + 41, 40):
        y = base + amp * (0.6 * math.sin(x / 310 + ph[0]) + 0.3 * math.sin(x / 130 + ph[1]) + 0.1 * math.sin(x / 57 + ph[2]))
        pts.append('%d,%.1f' % (x, y))
    return '<polygon points="%s %d,%d 0,%d" fill="%s"/>' % (' '.join(pts), W, H, H, color)
def stars(seed, n, color):
    r = random.Random(seed)
    return ''.join('<circle cx="%d" cy="%d" r="%.1f" fill="%s" fill-opacity="%.2f"/>' % (r.randint(0, W), r.randint(0, 520), r.choice([1, 1, 1.5, 2]), color, r.uniform(.3, .9)) for _ in range(n))
def meadow(dark):
    if not dark:
        bg = grad('s', [(0, '#bfe0ee'), (1, '#f3f6e6')]) + '<rect width="%d" height="%d" fill="url(#s)"/>' % (W, H)
        body = '<circle cx="1480" cy="250" r="96" fill="#fff6d6"/><circle cx="1480" cy="250" r="140" fill="#fff6d6" fill-opacity=".35"/>'
        body += hills(1, 640, 60, '#a9cf9a') + hills(2, 760, 70, '#86bb7c') + hills(3, 880, 60, '#5f9f63') + hills(4, 990, 40, '#3f7f4f')
    else:
        bg = grad('s', [(0, '#0b1626'), (1, '#1c2d3a')]) + '<rect width="%d" height="%d" fill="url(#s)"/>' % (W, H)
        body = stars(5, 140, '#dfe9f2') + '<circle cx="1480" cy="230" r="70" fill="#e9eedd"/><circle cx="1504" cy="214" r="62" fill="#0e1a29"/>'
        body += hills(1, 660, 60, '#1f3a3a') + hills(2, 770, 70, '#183331') + hills(3, 880, 60, '#12292b') + hills(4, 990, 40, '#0c1f22')
    return svg(body, bg)
def aero(dark):
    r = random.Random(11)
    if not dark: bg = grad('s', [(0, '#7fd0e8'), (.55, '#b9e8f2'), (1, '#eaf8f2')]); circ = '#ffffff'; band = '#ffffff'
    else: bg = grad('s', [(0, '#04162c'), (.6, '#0a2c4a'), (1, '#0f4a5c')]); circ = '#6fd6ff'; band = '#4fc3f7'
    body = '<rect width="%d" height="%d" fill="url(#s)"/>' % (W, H)
    for k, (x0, w) in enumerate([(-100, 620), (380, 520), (980, 700), (1500, 560)]):
        body += '<polygon points="%d,0 %d,0 %d,%d %d,%d" fill="%s" fill-opacity="%.2f"/>' % (x0 + 300, x0 + 300 + w, x0 + w - 300, H, x0 - 300, H, band, 0.10 if not dark else 0.07)
    for _ in range(28):
        cx, cy, rr = r.randint(0, W), r.randint(0, H), r.choice([14, 22, 34, 50, 78, 120])
        body += '<circle cx="%d" cy="%d" r="%d" fill="%s" fill-opacity="%.2f"/><circle cx="%d" cy="%d" r="%d" fill="none" stroke="%s" stroke-opacity="%.2f" stroke-width="2"/>' % (cx, cy, rr, circ, 0.10 if not dark else 0.06, cx, cy, rr, circ, 0.35 if not dark else 0.25)
    return svg(body, bg)
def paper(dark):
    bgc, line, accent = ('#f2ede0', '#d8cfba', '#c9a86a') if not dark else ('#1d211f', '#2e3531', '#8a7a4e')
    body = '<rect width="%d" height="%d" fill="%s"/>' % (W, H, bgc)
    for i in range(46):
        y0 = 40 + i * 24; pts = []
        for x in range(0, W + 31, 30):
            pts.append('%d,%.1f' % (x, y0 + 26 * math.sin(x / 260 + i * 0.21) + 12 * math.sin(x / 97 + i * 0.5)))
        body += '<polyline points="%s" fill="none" stroke="%s" stroke-width="%s" stroke-opacity="%.2f"/>' % (' '.join(pts), accent if i % 9 == 0 else line, 2 if i % 9 == 0 else 1.2, 0.8)
    return svg(body, '')
def signal(dark):
    if not dark: bg, grid, c1, c2 = '#eef2f7', '#c6d0de', '#4f7cff', '#ff7ab6'
    else: bg, grid, c1, c2 = '#0d1020', '#252c4a', '#6f8fff', '#ff6fb2'
    body = '<rect width="%d" height="%d" fill="%s"/>' % (W, H, bg)
    for x in range(-W, 2 * W, 80):
        body += '<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="%s" stroke-width="1.5"/>' % (W / 2 + (x - W / 2) * 0.12, 560, x, H, grid)
    for k in range(14):
        y = 560 + (H - 560) * (k / 14) ** 1.7
        body += '<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="%s" stroke-width="1.5"/>' % (y, W, y, grid)
    body += '<circle cx="960" cy="470" r="210" fill="%s" fill-opacity=".9"/>' % c1
    for k in range(8):
        body += '<rect x="740" y="%d" width="440" height="%d" fill="%s"/>' % (500 + k * 24, 6 + k * 1.5, bg)
    body += '<circle cx="1360" cy="300" r="44" fill="%s" fill-opacity=".9"/><circle cx="560" cy="360" r="26" fill="%s" fill-opacity=".8"/>' % (c2, c2)
    return svg(body, '')
for name, fn in (('meadow', meadow), ('aero', aero), ('paper', paper), ('signal', signal)):
    for dark in (False, True):
        fn_name = 'elto-%s-%s.svg' % (name, 'dark' if dark else 'light')
        open(fn_name, 'w').write(fn(dark)); print(fn_name)
