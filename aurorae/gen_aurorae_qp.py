#!/usr/bin/env python3
"""Generate the ElTo Quiet Precision Aurorae window decoration (light + dark) from tokens.json.
Data only: SVG + rc + metadata.desktop. No script, no fonts, no external references.
Usage: gen_aurorae_qp.py TOKENS.json OUTDIR"""
import json, os, sys
P, B, T, TB = 8, 1, 32, 12          # padding (resize only, transparent), hairline, title height, top corner cell width
R = 10                               # top corner radius (needs R <= TB)
BW, BH, BSP, BMT = 28, 24, 4, 4     # button w/h, spacing, top margin ((T-BH)/2)
GL = {  # Lucide (ISC) 24x24 paths, stroke drawn in 24-space
 'minimize': '<path d="M5 12h14"/>',
 'maximize': '<rect x="3" y="3" width="18" height="18" rx="2"/>',
 'restore':  '<rect width="14" height="14" x="8" y="8" rx="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/>',
 'close':    '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>'}
def pal(t, mode):
    c = t[mode]; dark = mode == 'dark'
    return dict(bg=c['background'], sf=c['surface'], s2=c['surfaceSecondary'], hv=c['surfaceHover'], tx=c['textPrimary'],
                t2=c['textSecondary'], bd=c['border'], bs=c['borderStrong'], dg=c['danger'], ondg='#171B19' if dark else '#FFFFFF')
def pieces(c, active):
    """9 cells (logical px). Returns dict name -> (w, h, svg-body). Outline = borderStrong (active) / border (inactive)."""
    fill = c['sf'] if active else c['bg']; ol = c['bs'] if active else c['bd']; dv = c['bd']
    W = P + TB; H = P + T; S = P + B
    # top-left corner cell W x H: titlebar fill with radius R at (P,P); outline inset 0.5; divider on last px row
    tl = ('<path d="M%d %dV%d A%d %d 0 0 1 %d %dH%d V%dZ" fill="%s"/>' % (P, H, P + R, R, R, P + R, P, W, H, fill) +
          '<path d="M%g %dV%d A%g %g 0 0 1 %d %gH%d" fill="none" stroke="%s" stroke-width="1"/>' % (P + .5, H, P + R, R - .5, R - .5, P + R, P + .5, W, ol) +
          '<rect x="%d" y="%d" width="%d" height="1" fill="%s"/>' % (P + B, H - 1, W - P - B, dv))
    top = ('<rect x="0" y="%d" width="%d" height="%d" fill="%s"/>' % (P, 20, T, fill) +
           '<rect x="0" y="%d" width="20" height="1" fill="%s"/>' % (P, ol) +
           '<rect x="0" y="%d" width="20" height="1" fill="%s"/>' % (H - 1, dv))
    # mirror top-left for top-right
    tr = '<g transform="translate(%d 0) scale(-1 1)">%s</g>' % (W, tl)
    left = '<rect x="%d" y="0" width="%d" height="20" fill="%s"/>' % (P, B, ol)
    right = '<rect x="0" y="0" width="%d" height="20" fill="%s"/>' % (B, ol)
    bl = '<rect x="%d" y="0" width="%d" height="%d" fill="%s"/>' % (P, B, B, ol)
    bt = '<rect x="0" y="0" width="20" height="%d" fill="%s"/>' % (B, ol)
    br = '<rect x="0" y="0" width="%d" height="%d" fill="%s"/>' % (B, B, ol)
    return {'topleft': (W, H, tl), 'top': (20, H, top), 'topright': (W, H, tr), 'left': (S, 20, left), 'center': (20, 20, ''),
            'right': (S, 20, right), 'bottomleft': (S, S, bl), 'bottom': (20, S, bt), 'bottomright': (S, S, br)}
def decoration_svg(c):
    cols = [P + TB, 20, P + TB]; rows = [P + T, 20, P + B]; xs = [0, cols[0], cols[0] + 20]
    ys = [0, rows[0], rows[0] + 20]; names = [['topleft', 'top', 'topright'], ['left', 'center', 'right'], ['bottomleft', 'bottom', 'bottomright']]
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % (sum(cols), sum(rows), sum(cols), sum(rows))]
    for active, gid in ((True, 'decoration'), (False, 'decoration-inactive')):
        pc = pieces(c, active); out.append('<g id="%s">' % gid)
        for ri in range(3):
            for ci in range(3):
                n = names[ri][ci]; w, h, body = pc[n]
                pid = (gid + '-' + n)
                out.append('<g id="%s" transform="translate(%d %d)"><rect width="%d" height="%d" fill="#808080" fill-opacity="0.012"/>%s</g>' % (pid, xs[ci], ys[ri], w, h, body))  # flat id'd groups: Aurorae/QtSvg does not address nested <svg> ids
        out.append('</g>')
    out.append('</svg>'); return '\n'.join(out) + '\n'
def button_svg(c, kind):
    def st(fill, glyph, op=1):
        return ('<rect width="%d" height="%d" rx="6" fill="%s" fill-opacity="%s"/>' % (BW, BH, fill, op) if fill else '') + \
               '<g transform="translate(7 5) scale(%g)" fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round">%s</g>' % (14 / 24, glyph, 1.75 * 24 / 14, GL[kind])
    cl = kind == 'close'
    states = {'active': st(None, c['t2']),
              'hover': st(c['dg'] if cl else c['hv'], c['ondg'] if cl else c['tx']),
              'pressed': st(c['dg'] if cl else c['bd'], c['ondg'] if cl else c['tx'], .85 if cl else 1),
              'inactive': st(None, c['t2'])}
    o = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % (BW, BH, BW, BH)]
    states['hover-inactive'] = states['hover']; states['pressed-inactive'] = states['pressed']
    # Aurorae renders only the "<state>-center" element, so the glyph must live inside it
    for k, v in states.items(): o.append('<g id="%s-center"><rect width="%d" height="%d" fill="#808080" fill-opacity="0.012"/>%s</g>' % (k, BW, BH, v))
    o.append('</svg>'); return '\n'.join(o) + '\n'
def rgb(h): return '%d,%d,%d,255' % tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
def rc(c):
    return f"""[General]
TitleAlignment=Left
TitleVerticalAlignment=Center
Animation=120
ActiveTextColor={rgb(c['tx'])}
InactiveTextColor={rgb(c['t2'])}
UseTextShadow=false
LeftButtons=
RightButtons=IAX
Shadow=false

[Layout]
BorderLeft={B}
BorderRight={B}
BorderBottom={B}
BorderTop=0
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=12
TitleEdgeRight=8
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=12
TitleEdgeRightMaximized=8
TitleBorderLeft={TB}
TitleBorderRight={TB}
TitleHeight={T}
ButtonWidth={BW}
ButtonHeight={BH}
ButtonSpacing={BSP}
ButtonMarginTop={BMT}
ExplicitButtonSpacer=8
PaddingTop={P}
PaddingBottom={P}
PaddingLeft={P}
PaddingRight={P}
"""
def build(t, out):
    for mode, name in (('light', 'ElToQP'), ('dark', 'ElToQPDark')):
        c = pal(t, mode); d = os.path.join(out, name); os.makedirs(d, exist_ok=True)
        open(d + '/decoration.svg', 'w').write(decoration_svg(c))
        for k in GL: open('%s/%s.svg' % (d, k), 'w').write(button_svg(c, k))
        open('%s/%src' % (d, name), 'w').write(rc(c))
        open(d + '/metadata.desktop', 'w').write('[Desktop Entry]\nName=ElTo Quiet Precision%s (design draft)\nComment=Flat window decoration, 1px hairline, Plex title, Lucide buttons. UNVERIFIED in KWin.\nX-KDE-PluginInfo-Name=%s\nX-KDE-PluginInfo-Author=ElTo\nX-KDE-PluginInfo-Version=0.1\nX-KDE-PluginInfo-License=GPL-3.0-or-later\n' % (' Dark' if mode == 'dark' else '', name))
if __name__ == '__main__':
    build(json.load(open(sys.argv[1])), sys.argv[2])
