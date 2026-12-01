#!/usr/bin/env python3
"""Quiet Precision wallpapers, original art: a hairline logarithmic spiral (the ElTo snail shell, abstracted) on the QP background.
SVG uses only plain paths, circles and rects (no filters), so Qt's SVG renderer should draw it. Stdlib only."""
import math
P={'light':dict(bg='#F3F4F2',line='#D9DEDA',line2='#E1E6E2',dot='#356B8C',a=.55),
   'dark': dict(bg='#171B19',line='#29312C',line2='#333D36',dot='#83B7D3',a=.45)}
SPECS={'desktop':(1500,600,36,0.19),'lock':(960,1240,40,0.18),'greeter':(960,-160,40,0.18)}
def spiral(cx,cy,a0,b,turns=5.2,rot=0.0):
    pts=[]; n=int(turns*120)
    for i in range(n+1):
        t=i/120*2*math.pi; r=a0*math.exp(b*t)
        pts.append((cx+r*math.cos(t+rot),cy+r*math.sin(t+rot)))
    return 'M'+' L'.join('%.1f %.1f'%p for p in pts)
def svg(kind,mode):
    c=P[mode]; cx,cy,a0,b=SPECS[kind]
    s1=spiral(cx,cy,a0,b); s2=spiral(cx,cy,a0,b,rot=math.pi) if kind=='desktop' else ''
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080" preserveAspectRatio="xMidYMid slice">'
      '<rect width="1920" height="1080" fill="%s"/>'
      '<path d="%s" fill="none" stroke="%s" stroke-width="1.5" stroke-linecap="round"/>'
      +('<path d="%s" fill="none" stroke="%s" stroke-width="1.5" stroke-linecap="round"/>'%(s2,c['line2']) if s2 else '')+
      '<circle cx="%d" cy="%d" r="4" fill="%s" fill-opacity="%s"/></svg>\n')%(c['bg'],s1,c['line'],cx,cy,c['dot'],c['a'])
for k in SPECS:
    for m in P: open('qp-%s-%s.svg'%(k,m),'w').write(svg(k,m))
print('ok')
