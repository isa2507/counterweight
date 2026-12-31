# Знаки афиши одной краской: головы, кубок, звенья, щит, стрелка. Всё белым по прозрачному, цвет даёт игра.
# И бумага: волокно (умножается) и непропечатка (точки цвета бумаги поверх всего).      signs.py
import os, math, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as G
from stamps import head
OUT=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/poster/'; C=300; COLS=6; B=1200
N=['Рогатый','Решётка','Колокол','Клин','Вентиль','Шип','Шестерня','Наковальня','Якорь']
def cell(fn):
    im=Image.new('L',(B,B),0); d=ImageDraw.Draw(im); q=B/300; fn(d,lambda *p:[150*q+v*q for v in p],q); return im
CUP=[(27,0),(27,-9),(9,-16),(7,-36),(18,-50),(36,-63),(43,-86),(45,-113)]
def cup(d,p_,q_,hole=False):
    q=q_*2.0; p=lambda *v:p_(*[2.0*x+(6 if i%2 else 0) for i,x in enumerate(v)])
    pts=[(x,y+57) for x,y in CUP]+[(-x,y+57) for x,y in CUP[::-1]]
    for s in(-1,1): x,y=s*45,-22; d.ellipse(p(x-25,y-25,x+25,y+25),outline=255,width=int(8*q))
    d.polygon([v for a in pts for v in p(*a)],fill=255)
    if hole: d.polygon([v for a in pts for v in p(a[0]*.76,-3+(a[1]+3)*.84)],fill=0)
def link(d,p,q,hole=True): d.rounded_rectangle(p(-125,-62,125,62),62*q,fill=255); d.rounded_rectangle(p(-92,-29,92,29),29*q,fill=0)
def thin(d,p,q): link(d,p,q); d.rounded_rectangle(p(-118,-55,118,55),55*q,fill=0); d.rounded_rectangle(p(-99,-36,99,36),36*q,fill=255); d.rounded_rectangle(p(-92,-29,92,29),29*q,fill=0)
S0=[(-104,-120),(-52,-108),(0,-128),(52,-108),(104,-120),(108,-20),(86,50),(46,100),(0,132),(-46,100),(-86,50),(-108,-20)]
def shield(d,p,q): d.polygon([v for a in S0 for v in p(*a)],fill=255)
def rim(d,p,q):
    shield(d,p,q); d.polygon([v for x,y in S0 for v in p(x*.90,y*.91)],fill=0)
def arrow(d,p,q): d.polygon(p(-60,-100,10,-100,80,0,10,100,-60,100,10,0),fill=255)
def lock(d,p,q): d.rounded_rectangle(p(-50,-104,50,30),50*q,outline=255,width=int(22*q)); d.rounded_rectangle(p(-78,-26,78,100),12*q,fill=255); d.ellipse(p(-16,8,16,40),fill=0); d.rectangle(p(-7,30,7,66),fill=0)
def hand(d,p,q): d.polygon(p(0,-120,90,110,-90,110),fill=255)
def tick(d,p,q): d.line(p(-90,0,-26,70,96,-80),fill=255,width=int(34*q),joint='curve')
sh=Image.new('L',(C*COLS,C*5),0)
heads=[head(n) for n in N]
def cut(im,lo,hi): return im.point(lambda v:255 if lo<v<=hi else 0)
L=[cut(h,60,255) for h in heads]+[cut(h,190,255) for h in heads]+[cell(f) for f in(cup,lambda d,p,q:cup(d,p,q,True),link,thin,shield,rim,arrow,lock,hand,tick)]
for i,im in enumerate(L): sh.paste(im.resize((C-8,C-8),Image.LANCZOS),(i%COLS*C+4,i//COLS*C+4))
a=np.asarray(sh); im=np.dstack([np.full_like(a,255)]*3+[a])
def put(im,n,**k): im.save(OUT+n+'.webp',method=6,exact=True,**k); open(OUT+n+'.webp.import','w').write('[remap]\n\nimporter="keep"\n')
put(Image.fromarray(im),'signs',quality=90)
rng=np.random.RandomState(7); Z=1024; w=dict(mode='wrap')
f=G(rng.rand(Z,Z),(.7,5),**w); f=(f-f.mean())/f.std(); b=G(rng.rand(Z,Z),40,**w); b=(b-b.mean())/b.std(); v=(247+f*2.6+b*1.4).clip(0,255).astype('u1'); put(Image.fromarray(v).convert('RGB'),'paper',quality=80)
g=G(rng.rand(Z,Z),1.1,**w); g=(g-g.mean())/g.std(); b=G(rng.rand(Z,Z),18,**w); b=(b-b.mean())/b.std(); h=np.clip((g*.90+b*.50-2.62)*3,0,1); put(Image.fromarray(np.dstack([np.full((Z,Z),255,'u1')]*3+[(h*215).astype('u1')])),'speck',quality=80)
