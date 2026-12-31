# Знаки двенадцати способностей одной краской, как в signs.py: белым по прозрачному, цвет даёт игра.      icons.py
import os, math, numpy as np
from PIL import Image, ImageDraw
OUT=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/poster/'; C=384; COLS=4; B=1200; Q=B/300
P=lambda pts:[(150*Q+x*Q,150*Q+y*Q) for x,y in pts]
def pg(d,pts,f=255): d.polygon(P(pts),fill=f)
def ln(d,pts,w,f=255):
    d.line(P(pts),fill=f,width=int(w*Q),joint='curve')
def ci(d,x,y,r,f=255): d.ellipse(P([(x-r,y-r),(x+r,y+r)]),fill=f)
def ri(d,x,y,r,w,f=255): ci(d,x,y,r,f); ci(d,x,y,r-w,0)
def rc(d,x0,y0,x1,y1,f=255,r=0): d.rounded_rectangle(P([(x0,y0),(x1,y1)]),r*Q,fill=f)
def tip(d,x,y,a,s,f=255): c,n=math.cos(a),math.sin(a); pg(d,[(x+c*s,y+n*s),(x-c*s*.62-n*s*.86,y-n*s*.62+c*s*.86),(x-c*s*.28,y-n*s*.28),(x-c*s*.62+n*s*.86,y-n*s*.62-c*s*.86)],f)
def arc(d,r,a0,a1,w,x=0,y=0,f=255): d.arc(P([(x-r,y-r),(x+r,y+r)]),a0,a1,fill=f,width=int(w*Q))
def iron(d,x,y,r):                                   # ядро: круг с бликом-серпом
    ci(d,x,y,r); ci(d,x,y,r*.74,0); ci(d,x+r*.10,y+r*.10,r*.60); 
def bank(d):
    for y in(-1,1):
        rc(d,-126,y*112-12,126,y*112+12)
        for x in range(-108,121,36): pg(d,[(x-9,y*112-y*12),(x+1,y*112-y*12),(x+9,y*112+y*12),(x-1,y*112+y*12)],0)
    ln(d,[(-108,62),(-56,-88),(0,88),(38,-26)],17); iron(d,64,-52,38)
def hook(d):
    a=-math.pi/4; T=lambda x,y:(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a))
    pg(d,[T(*p) for p in[(146,0),(56,-36),(50,-14),(-24,-14),(-24,14),(50,14),(56,36)]])
    for q in(-1,1): pg(d,[T(*p) for p in[(64,q*22),(-2,q*74),(-20,q*56),(26,q*14)]])
    ln(d,[T(62,0),T(116,0)],7,0)
    for x in(-54,-92,-130): X,Y=T(x,0); ri(d,X,Y,24,10)
def head_(d,x,y,a,s,f=255): c,n=math.cos(a),math.sin(a); pg(d,[(x+c*s,y+n*s),(x-n*s*.80,y+c*s*.80),(x+n*s*.80,y-c*s*.80)],f)
def triple(d):
    for a in(-36,0,36):
        g=math.radians(a-90); X,Y=math.cos(g)*150,math.sin(g)*150+88; w=17
        pg(d,[(math.cos(g)*26,88+math.sin(g)*26),(X-math.sin(g)*w,Y+math.cos(g)*w),(X+math.sin(g)*w,Y-math.cos(g)*w)]); ci(d,X,Y,46,0); iron(d,X,Y,38)
    ci(d,0,104,16)
def swap(d):
    for q in(0,180):
        arc(d,98,200+q,328+q,24); g=math.radians(328+q); head_(d,math.cos(g)*86,math.sin(g)*86,g+math.pi/2+.10,46)
    ci(d,-36,0,29); ri(d,36,0,29,10)
def mirror(d):
    arc(d,176,-46,46,40,-70,0); arc(d,162,-30,8,7,-70,0,0)
    ln(d,[(-96,-92),(44,0)],18); ln(d,[(44,0),(-52,60)],18); a=math.atan2(60,-96); head_(d,-52,60,a,52); ci(d,-104,-97,26)
def wall(d):
    for k in(-1,0,1):
        y=k*82; rc(d,-60,y-37,60,y+37,r=5); rc(d,-46,y-23,46,y+23,0); ln(d,[(-44,y-21),(44,y+21)],10); ln(d,[(-44,y+21),(44,y-21)],10)
        for x in(-53,53):
            for v in(-30,30): ci(d,x,y+v,4,0)
    for y in(-82,0,82): ln(d,[(-128,y),(-82,y)],12); ln(d,[(-82,y),(-98,y-15)],10); ln(d,[(-82,y),(-98,y+15)],10)
def pulse(d):
    for r,w in((132,12),(98,9)):
        for a in range(0,360,60): arc(d,r,a+8,a+52,w)
    ci(d,0,0,82,0); pg(d,[(18,-88),(-44,10),(-6,10),(-20,88),(46,-18),(6,-18),(34,-88)])
def snare(d):
    for q in(-1,1):
        arc(d,112,(200 if q<0 else 20),(340 if q<0 else 160),24)
        for k in range(-2,3): g=math.radians(q*90+k*27); X,Y=math.cos(g),math.sin(g); pg(d,[(X*96-Y*17,Y*96+X*17),(X*42,Y*42),(X*96+Y*17,Y*96-X*17)])
        rc(d,min(q*96,q*138),-17,max(q*96,q*138),17,r=5); ci(d,q*120,0,7,0)
    ri(d,0,0,25,9); ci(d,0,0,8)
HEAD=[(-46,58),(-52,-22),(-38,-60),(0,-78),(38,-60),(52,-22),(46,58),(20,82),(-20,82)]
def decoy(d):
    h=lambda x,y,k,f:pg(d,[(x+a*k,y+b*k) for a,b in HEAD],f)
    pts=[(42+a*1.12,-24+b*1.12) for a,b in HEAD]; pts.append(pts[0]); L=[]      # двойник пунктиром
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
        n=max(1,int(math.hypot(x1-x0,y1-y0)/6)); L+=[(x0+(x1-x0)*i/n,y0+(y1-y0)*i/n) for i in range(n)]
    for i in range(0,len(L)-3,6): ln(d,L[i:i+4],11)
    h(-32,20,1.30,0); h(-32,20,1.14,255); rc(d,-74,2,10,18,0); [rc(d,-38+k*20-4,34,-38+k*20+4,84,0) for k in(-1,0,1)] ; rc(d,-36,-60,-28,-12,0)
def chain(d):
    for q in(-1,1): ri(d,q*88,q*-44,52,19)
    a=math.atan2(-44,88); T=lambda x,y:(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a))
    def lk(x,rx,ry,w):
        n=60; o=[T(x+math.copysign(abs(math.cos(math.tau*i/n))**.62,math.cos(math.tau*i/n))*rx,math.copysign(abs(math.sin(math.tau*i/n))**.62,math.sin(math.tau*i/n))*ry) for i in range(n)]; ln(d,o+o[:2],w)
    pg(d,[T(-64,-30),T(64,-30),T(64,30),T(-64,30)],0); lk(-30,37,21,14); lk(30,37,21,14)
    for q in(-1,1): X,Y=T(q*98,0); arc(d,43,0,360,19,q*88,q*-44)
def fire(d):                                         # ядро летит вправо вверх, пламя рвётся назад
    a=-math.pi/4; T=lambda x,y:(x*math.cos(a)-y*math.sin(a)+30,x*math.sin(a)+y*math.cos(a)-30)
    def lick(x0,y0,L,w,b,f=255):                     # язык: корень у ядра, кончик загнут
        up,dn=[],[]
        for i in range(31):
            t=i/30; q=w*math.sqrt(min(1,t/.18)*(2-min(1,t/.18)))*(1-t)**.7; cy=y0+b*math.sin(t*math.pi*1.45)*.8+b*t*t*.6; up.append(T(x0-L*t,cy-q)); dn.append(T(x0-L*t,cy+q))
        pg(d,up+dn[::-1],f)
    lick(20,-2,214,40,-16); lick(34,-52,150,23,-26); lick(34,52,168,25,22)
    ci(d,*T(46,0),70,0); iron(d,*T(46,0),60)
def zap(d):                                          # ток от бойца к ядру
    ri(d,-98,92,36,15); iron(d,94,-90,46)
    g=math.atan2(-182,192); T=lambda x,y:(x*math.cos(g)-y*math.sin(g)-2,x*math.sin(g)+y*math.cos(g)+1)
    pg(d,[T(*p) for p in[(-96,20),(-2,-46),(-12,-2),(82,-20),(4,46),(14,4)]])
    for x,y,q in((-112,18,1),(-22,112,-1),(118,-10,-1),(20,-116,1)): ln(d,[(x-14,y+12*q),(x+2,y-4*q),(x-2,y+6*q),(x+14,y-12*q)],9)
F=[bank,hook,triple,swap,mirror,wall,pulse,snare,decoy,chain,fire,zap]
sh=Image.new('L',(C*COLS,C*3),0)
for i,f in enumerate(F):
    im=Image.new('L',(B,B),0); f(ImageDraw.Draw(im)); sh.paste(im.resize((C-8,C-8),Image.LANCZOS),(i%COLS*C+4,i//COLS*C+4))
a=np.asarray(sh); Image.fromarray(np.dstack([np.full_like(a,255)]*3+[a])).save(OUT+'tricks.webp',method=6,exact=True,quality=90)
open(OUT+'tricks.webp.import','w').write('[remap]\n\nimporter="keep"\n')
