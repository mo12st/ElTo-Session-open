"""ElTo Trail sidebar icons, concept. Drawn from scratch on a 100 unit grid; no Apple or WhiteSur artwork."""
import math
from PIL import Image, ImageDraw, ImageFilter

def _lerp(a,b,t): return tuple(int(a[i]*(1-t)+b[i]*t) for i in range(3))
class C:
    def __init__(s,S):
        s.S=S; s.W=S*8; s.k=s.W/100.0
        s.im=Image.new("RGBA",(s.W,s.W),(0,0,0,0))
    def grad(s,mask,top,bot,box):
        y0,y1=int(box[1]*s.k),int(box[3]*s.k)
        g=Image.new("RGBA",(s.W,s.W),(0,0,0,0)); d=ImageDraw.Draw(g)
        for y in range(max(0,y0),min(s.W,y1+1)):
            t=(y-y0)/max(1,y1-y0); d.line([(0,y),(s.W,y)],fill=_lerp(top,bot,min(1,max(0,t)))+(255,))
        out=Image.new("RGBA",(s.W,s.W),(0,0,0,0)); out.paste(g,(0,0),mask); s.im.alpha_composite(out)
    def rr(s,x0,y0,x1,y1,r,top,bot=None):
        m=Image.new("L",(s.W,s.W),0); k=s.k
        ImageDraw.Draw(m).rounded_rectangle([x0*k,y0*k,x1*k,y1*k],radius=r*k,fill=255)
        s.grad(m,top,bot or top,(x0,y0,x1,y1))
    def poly(s,pts,top,bot=None):
        m=Image.new("L",(s.W,s.W),0); k=s.k
        ImageDraw.Draw(m).polygon([(x*k,y*k) for x,y in pts],fill=255)
        ys=[p[1] for p in pts]; s.grad(m,top,bot or top,(0,min(ys),0,max(ys)))
    def ell(s,x0,y0,x1,y1,top,bot=None):
        m=Image.new("L",(s.W,s.W),0); k=s.k
        ImageDraw.Draw(m).ellipse([x0*k,y0*k,x1*k,y1*k],fill=255)
        s.grad(m,top,bot or top,(x0,y0,x1,y1))
    def line(s,pts,w,col,a=255):
        d=ImageDraw.Draw(s.im); k=s.k
        d.line([(x*k,y*k) for x,y in pts],fill=col+(a,),width=int(w*k),joint="curve")
        r=w*k/2
        for x,y in (pts[0],pts[-1]): d.ellipse([x*k-r,y*k-r,x*k+r,y*k+r],fill=col+(a,))
    def shadow(s,dy=2.0,a=0.28,bl=1.6):
        sh=Image.new("RGBA",(s.W,s.W),(0,0,0,0))
        sh.putalpha(s.im.split()[-1].filter(ImageFilter.GaussianBlur(bl*s.k)).point(lambda v:int(v*a)))
        o=Image.new("RGBA",(s.W,s.W),(0,0,0,0)); o.alpha_composite(sh,(0,int(dy*s.k))); o.alpha_composite(s.im); s.im=o
    def out(s):
        return s.im.resize((s.S,s.S),Image.LANCZOS)

WHITE=(255,255,255)
def folder(S,top,bot,back,glyph=None):
    c=C(S)
    c.rr(6,20,52,40,6,back,back); c.rr(6,28,94,84,8,back,back)
    c.rr(6,34,94,84,8,top,bot)
    c.line([(12,35),(88,35)],1.2,WHITE,90)
    if glyph: glyph(c)
    c.shadow(); return c.out()

def g_doc(c):
    c.rr(36,44,64,76,3,WHITE); c.poly([(56,44),(64,52),(56,52)],(215,225,232))
    for y in (58,64,70): c.line([(41,y),(59,y)],2.0,(0x35,0x6B,0x8C))
def g_down(c):
    c.line([(50,45),(50,66)],7,WHITE); c.poly([(37,60),(63,60),(50,75)],WHITE); c.line([(38,78),(62,78)],4,WHITE)
def g_pic(c):
    c.rr(34,44,66,76,4,WHITE)
    c.poly([(36,74),(48,56),(56,67),(61,60),(64,74)],(0x4F,0xBF,0x8A),(0x2C,0x8F,0xA8)); c.ell(54,48,62,56,(0xF2,0xC0,0x6B))
def g_music(c):
    c.line([(54,50),(54,69)],4,WHITE); c.line([(54,50),(64,53)],4,WHITE); c.ell(44,64,56,76,WHITE)
def g_video(c):
    c.rr(34,46,66,76,5,WHITE); c.poly([(46,53),(46,69),(60,61)],(0xB5,0x62,0x7E))

def home(S):
    c=C(S)
    c.rr(22,46,78,88,4,(0xFB,0xF3,0xE4),(0xE8,0xC7,0x9A))
    c.poly([(8,52),(50,14),(92,52),(84,56),(50,26),(16,56)],(0xE8,0x7C,0x6C),(0xB5,0x4A,0x56))
    c.poly([(14,53),(50,18),(86,53),(50,40)],(0xE8,0x7C,0x6C),(0xC9,0x5C,0x62))
    c.rr(43,62,57,88,3,(0x4A,0x82,0xA0),(0x2A,0x56,0x70)); c.rr(28,56,38,66,2,(0xBF,0xDD,0xEC),(0x83,0xB7,0xD3))
    c.rr(62,56,72,66,2,(0xBF,0xDD,0xEC),(0x83,0xB7,0xD3))
    c.shadow(); return c.out()
def computer(S):
    c=C(S)
    c.rr(8,14,92,68,7,(0x8F,0xA6,0xB4),(0x4E,0x62,0x70))
    c.rr(13,19,87,63,4,(0x6B,0xB7,0xD6),(0x2E,0x6A,0x8E))
    c.poly([(13,52),(40,36),(58,50),(70,40),(87,52),(87,59),(13,59)],(0x3F,0x8C,0xB0),(0x24,0x55,0x74))
    c.ell(64,24,76,36,(0xFF,0xF1,0xC8),(0xF2,0xC0,0x6B))
    c.rr(42,68,58,80,2,(0x9C,0xB0,0xBC),(0x68,0x7C,0x89)); c.rr(28,80,72,88,4,(0xB4,0xC4,0xCE),(0x7C,0x90,0x9C))
    c.shadow(); return c.out()
def trash(S):
    c=C(S)
    c.poly([(24,32),(76,32),(71,86),(29,86)],(0xDD,0xE6,0xEC),(0x9F,0xB2,0xBF))
    for x in (38,50,62): c.line([(x,42),(x+ (x-50)*0.06,78)],3.2,(0x7C,0x90,0x9C))
    c.rr(18,20,82,30,4,(0xC4,0xD2,0xDB),(0x8C,0xA0,0xAD)); c.rr(38,10,62,22,4,(0xC4,0xD2,0xDB),(0x8C,0xA0,0xAD))
    c.shadow(); return c.out()
def usb(S):
    c=C(S)
    c.rr(14,34,86,76,9,(0xA8,0xB8,0xC4),(0x5E,0x70,0x7E))
    c.rr(14,34,86,50,9,(0xD2,0xDD,0xE5),(0xA8,0xB8,0xC4))
    c.rr(22,56,60,68,3,(0x3A,0x46,0x50)); c.ell(70,57,80,67,(0x4F,0xBF,0x8A),(0x2B,0x93,0x63))
    c.rr(86,44,94,66,2,(0xD8,0xB0,0x5E),(0xA8,0x7E,0x32))
    c.shadow(); return c.out()
def tag(S,col):
    c=C(S); lt=_lerp(col,WHITE,0.35)
    c.ell(18,18,82,82,lt,col); c.ell(30,26,52,42,_lerp(col,WHITE,0.7)); c.shadow(1.5,0.3,1.2); return c.out()

TAGS=[(0xE8,0x6A,0x5E),(0xF2,0xA3,0x4B),(0xF2,0xD0,0x5A),(0x4F,0xBF,0x8A),(0x4A,0x9B,0xD9),(0x9A,0x7B,0xD6)]
GOLD=((0xF7,0xCF,0x6B),(0xE0,0xA0,0x3C),(0xB9,0x7C,0x26))
def mk(top,bot,back,g): return lambda S: folder(S,top,bot,back,g)
ICONS=[("home","الرئيسية",home),("computer","الكمبيوتر",computer),
 ("demo","Demo",mk(GOLD[0],GOLD[1],GOLD[2],None)),
 ("docs","المستندات",mk((0x7F,0xB8,0xE0),(0x3E,0x7F,0xB0),(0x2F,0x66,0x90),g_doc)),
 ("downloads","التنزيلات",mk((0x6A,0xD1,0xA0),(0x2F,0xA0,0x6E),(0x23,0x80,0x58),g_down)),
 ("pictures","الصور",mk((0xF0,0x9F,0xB4),(0xD0,0x6A,0x88),(0xA8,0x4E,0x6B),g_pic)),
 ("music","الموسيقى",mk((0xB4,0x9B,0xE6),(0x7A,0x62,0xC4),(0x5E,0x4A,0xA0),g_music)),
 ("videos","الفيديو",mk((0xF4,0xB0,0x6A),(0xD8,0x7E,0x3A),(0xB0,0x5E,0x24),g_video)),
 ("trash","سلة المحذوفات",trash),("usb","فلاشة USB",usb)]
