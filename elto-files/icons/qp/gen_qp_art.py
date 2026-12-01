#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Source for the Quiet Precision content art (folder, document badges, picture frame).
# Original vector drawings for ElTo (Theme track spec, geometry from its gen.py). Run: python3 gen_qp_art.py
# writes light and dark SVGs next to this file. No third-party artwork.
import os
FONT = "IBM Plex Sans, Noto Sans, sans-serif"
HERE = os.path.dirname(os.path.abspath(__file__))
def folder(d, full):
    tab,t1,t2,ed=('#4C7E98','#6DA3C0','#4C84A3','#1d3d4f') if d else ('#6FA6C4','#93C0D8','#5D9BBA','#285775')
    inner='<rect x="12" y="19" width="40" height="10" rx="2" fill="#fff" opacity=".85" transform="rotate(-2 32 24)"/><rect x="14" y="16" width="36" height="10" rx="2" fill="#E9ECE9" opacity=".9" transform="rotate(1.5 32 21)"/>' if full else ''
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>'
     '<ellipse cx="32" cy="57.5" rx="22" ry="2.6" fill="#000" opacity=".16"/>'
     '<path d="M6 14a4 4 0 0 1 4-4h14l5 5h25a4 4 0 0 1 4 4v33a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4Z" fill="%s"/>%s'
     '<path d="M6 25a4 4 0 0 1 4-4h44a4 4 0 0 1 4 4v26a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4Z" fill="url(#g)"/>'
     '<path d="M10.5 21.5h43" stroke="#fff" stroke-opacity=".45" stroke-width="1.2" stroke-linecap="round"/>'
     '<path d="M6.5 50v1a3.5 3.5 0 0 0 3.5 3.5h44a3.5 3.5 0 0 0 3.5-3.5v-1" fill="none" stroke="%s" stroke-opacity=".28" stroke-width="1"/></svg>')%(t1,t2,tab,inner,ed)
BADGE={'pdf':('PDF','#B74747'),'txt':('TXT','#68716B'),'zip':('ZIP','#356B8C'),'md':('MD','#3A7D5C'),'doc':('DOC','#3B6FB0'),'file':('','#68716B')}
def doc(d, kind):
    p1,p2,st,ln,fold=('#3A443E','#2C342F','#56635B','#6E7E75','#1E2521') if d else ('#FFFFFF','#EEF1EE','#BFC8C2','#C9D0CB','#DDE3DF')
    lab,col=BADGE[kind]
    badge='<rect x="20" y="44" width="24" height="9" rx="3" fill="%s"/><text x="32" y="51.2" font-family="%s" font-size="6.4" font-weight="700" fill="#fff" text-anchor="middle">%s</text>'%(col,FONT,lab) if lab else ''
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>'
      '<ellipse cx="32" cy="58" rx="17" ry="2.4" fill="#000" opacity=".16"/>'
      '<path d="M14 8a3 3 0 0 1 3-3h19l14 14v37a3 3 0 0 1-3 3H17a3 3 0 0 1-3-3Z" fill="url(#g)" stroke="%s" stroke-width="1"/>'
      '<path d="M36 5v11a3 3 0 0 0 3 3h11Z" fill="%s" stroke="%s" stroke-width="1" stroke-linejoin="round"/>'
      '<path d="M20 26h24M20 31h24M20 36h16" stroke="%s" stroke-width="1.8" stroke-linecap="round"/>%s</svg>')%(p1,p2,st,fold,st,ln,badge)
def pic(seed=0):
    pal=[('#F4B183','#E8745A','#2F5D62','#1F3E44'),('#9CC6DB','#5B8FB0','#3A5F4C','#274436'),('#F1D58A','#D9A441','#6C4F8F','#44305E')][seed%3]
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient><clipPath id="c"><rect x="8" y="12" width="48" height="38" rx="4"/></clipPath></defs>'
     '<ellipse cx="32" cy="57.5" rx="21" ry="2.4" fill="#000" opacity=".16"/>'
     '<rect x="7" y="11" width="50" height="40" rx="5" fill="#fff"/><g clip-path="url(#c)"><rect x="8" y="12" width="48" height="38" fill="url(#g)"/><circle cx="44" cy="23" r="5" fill="#fff" opacity=".85"/>'
     '<path d="M8 50V38c8-8 14-9 22-2s16 4 26-4v18Z" fill="%s"/><path d="M8 50V44c10-5 18-3 26 1s14 1 22-3v8Z" fill="%s"/></g><rect x="7.5" y="11.5" width="49" height="39" rx="4.5" fill="none" stroke="#000" stroke-opacity=".14"/></svg>')%(pal[0],pal[1],pal[2],pal[3])
def w(n, s): open(os.path.join(HERE, n + ".svg"), "w").write(s)
for m, d in (("light", False), ("dark", True)):
    w("folder-" + m, folder(d, False)); w("folder-items-" + m, folder(d, True))
    for k in BADGE: w("doc-%s-%s" % (k, m), doc(d, k))
w("picture", pic(0))
