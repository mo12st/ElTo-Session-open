import json, sys, subprocess
sys.path.insert(0, '/downloads/qp/aurorae')
import gen_aurorae_qp as G
t = json.load(open('/downloads/qp/tokens.json'))
FONT = "'Noto Sans','DejaVu Sans',sans-serif"
def window(mode, active, w, h, title, shadow=False, x=0, y=0, body=True, z=1):
    """w,h = window size WITHOUT padding (logical px). Composite from the same piece functions the generator uses."""
    c = G.pal(t, mode); pc = G.pieces(c, active); P = G.P
    W, H = w + 2 * P, h + 2 * P
    cw = G.P + G.TB; rh = G.P + G.T; sb = G.P + G.B
    cells = {'topleft': (0, 0, cw, rh), 'top': (cw, 0, W - 2 * cw, rh), 'topright': (W - cw, 0, cw, rh),
             'left': (0, rh, sb, H - rh - sb), 'center': (sb, rh, W - 2 * sb, H - rh - sb), 'right': (W - sb, rh, sb, H - rh - sb),
             'bottomleft': (0, H - sb, sb, sb), 'bottom': (sb, H - sb, W - 2 * sb, sb), 'bottomright': (W - sb, H - sb, sb, sb)}
    s = '<svg width="%d" height="%d" viewBox="0 0 %d %d" style="position:absolute;left:0;top:0">' % (W, H, W, H)
    for n, (x0, y0, ww, hh) in cells.items():
        bw, bh, body_ = pc[n]
        s += '<svg x="%d" y="%d" width="%d" height="%d" viewBox="0 0 %d %d" preserveAspectRatio="none" overflow="hidden">%s</svg>' % (x0, y0, ww, hh, bw, bh, body_)
    # buttons right to left: close, maximize, minimize (IAX = minimize, maximize, close from left)
    bx = W - P - 8 - G.BW
    for k in ('close', 'maximize', 'minimize'):
        sv = G.button_svg(c, k); inner = sv[sv.index('<g id="%s"' % ('active' if active else 'inactive')):]
        inner = inner[:inner.index('</g>') + 4] if k != 'restore' else inner
        # the glyph group is nested in the state group: take everything up to the matching state end
        st = 'active' if active else 'inactive'
        i0 = sv.index('<g id="%s">' % st); i1 = sv.index('</g></g>', i0) + 8 if '</g></g>' in sv[i0:] else None
        seg = sv[i0:i1]
        s += '<g transform="translate(%d %d)">%s</g>' % (bx, P + G.BMT, seg); bx -= G.BW + G.BSP
    s += '</svg>'
    col = c['tx'] if active else c['t2']
    ttl = '<div style="position:absolute;left:%dpx;top:%dpx;height:%dpx;font:500 13px %s;line-height:%dpx;color:%s">%s</div>' % (P + 12, P, G.T, FONT, G.T, col, title)
    cont = ''
    if body:
        cx, cy = P + 1, P + G.T; cwid, chei = w - 2, h - G.T - 1
        cont = '<div style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;overflow:hidden">' % (cx, cy, cwid, chei, c['bg'])
        cont += '<div style="position:absolute;left:0;top:0;width:96px;bottom:0;background:%s;border-right:1px solid %s"></div>' % (c['s2'], c['bd'])
        cont += '<div style="position:absolute;left:112px;top:14px;right:14px;height:%dpx;background:%s;border:1px solid %s;border-radius:8px"></div>' % (chei - 28, c['sf'], c['bd'])
        for i, wd in enumerate((70, 120, 90)):
            cont += '<div style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:8px;border-radius:4px;background:%s"></div>' % (128, 32 + i * 26, wd, c['hv'] if mode == 'light' else c['hv'])
        cont += '</div>'
    sh = ''
    if shadow:
        sh = '<div style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:%dpx;border-radius:10px;box-shadow:0 %dpx %dpx rgba(%s,%s)"></div>' % (P, P, w, h, 6 if active else 2, 20 if active else 8, '32,37,34' if mode == 'light' else '0,0,0', .18 if active else .10)
    return '<div style="position:absolute;left:%dpx;top:%dpx;width:%dpx;height:%dpx;z-index:%d">%s%s%s%s</div>' % (x - P, y - P, W, H, z, sh, cont, s, ttl)
def label(txt, x, y, col='#202522'):
    return '<div style="position:absolute;left:%dpx;top:%dpx;font:12px %s;color:%s">%s</div>' % (x, y, FONT, col, txt)
def page(inner, w, h, bg='#ECEEEB'):
    return '<html><body style="margin:0"><div style="position:relative;width:%dpx;height:%dpx;background:%s;overflow:hidden;font-family:%s">%s</div></body></html>' % (w, h, bg, FONT, inner)
# sheet 1: four states, plus shadow decision
W, H = 1500, 800
L, D = '#F3F4F2', '#171B19'
h = ''
h += '<div style="position:absolute;left:0;top:0;width:750px;height:330px;background:%s"></div><div style="position:absolute;left:750px;top:0;width:750px;height:330px;background:%s"></div>' % (L, D)
ww, wh = 330, 220
for i, (mode, act, tt) in enumerate((('light', True, 'Settings'), ('light', False, 'Settings'), ('dark', True, 'Settings'), ('dark', False, 'Settings'))):
    x = 40 + i * 360 if i < 2 else 750 + 30 + (i - 2) * 360
    if i == 1: x = 40 + 360
    x = [30, 390, 780, 1140][i]
    h += window(mode, act, ww, wh, 'Settings  ' + ('(focused)' if act else '(unfocused)'), x=x, y=50)
    h += label('%s, %s' % (mode, 'focused' if act else 'unfocused'), x, 20, '#202522' if mode == 'light' else '#E9EEE9')
# row 2: flat vs shadow exception: two overlapping windows on the desktop wallpaper-like bg
for j, (sh, ttl) in enumerate(((False, 'Option A: flat, outline only (default)'), (True, 'Option B: window shadow exception'))):
    ox = 30 + j * 740
    h += '<div style="position:absolute;left:%dpx;top:350px;width:690px;height:420px;background:%s;border:1px solid #D9DEDA"></div>' % (ox - 1, L)
    h += label(ttl, ox + 8, 358)
    h += window('light', False, 300, 190, 'Files', shadow=sh, x=ox + 40, y=400, z=1)
    h += window('light', True, 330, 210, 'Settings', shadow=sh, x=ox + 250, y=460, z=2)
open('/downloads/qp/aurorae/mock1.html', 'w').write(page(h, W, H, '#E4E7E3'))
# sheet 2: scale check, one window top-left corner + buttons per scale, drawn at the scale by Chrome
def crop_page(mode):
    return page(window(mode, True, 300, 120, 'Settings', x=8, y=8), 330, 150, '#F3F4F2' if mode == 'light' else '#171B19')
open('/downloads/qp/aurorae/scale_light.html', 'w').write(crop_page('light'))
open('/downloads/qp/aurorae/scale_dark.html', 'w').write(crop_page('dark'))
