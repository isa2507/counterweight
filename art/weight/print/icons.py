# Знаки способностей одной краской, как в signs.py: белым по прозрачному, цвет даёт игра.      icons.py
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
def magnet(d):                                       # подкова полюсами вверх, к ней летят ядра
    arc(d,96,0,180,46,0,24); rc(d,-96,-44,-50,26); rc(d,50,-44,96,26); rc(d,-104,-22,-42,-10,0); rc(d,42,-22,104,-10,0)
    for x in(-73,73): iron(d,x,-106,25)
    for x in(-26,0,26): ln(d,[(x,-116),(x,-84)],9); head_(d,x,-62,math.pi/2,24)
def veil(d):                                         # ядро висит в полосе
    for x in(-40,40): ln(d,[(x+math.sin(i/30*math.tau*1.5)*12,-136+i*272/30) for i in range(31)],15)
    for y in(-92,92): [ln(d,[(-14,y+q),(14,y+q)],8) for q in(-18,0,18)]
    ci(d,0,0,62,0); iron(d,0,0,50)
    for y in(-22,0,22): ln(d,[(78,y),(128-abs(y),y)],10)
def mark(d):                                         # возврат к метке
    for a in range(0,360,90): arc(d,58,a+14,a+76,13,-52,66)
    ci(d,-52,66,20); arc(d,104,196,378,20,6,38); g=math.radians(18); X,Y=6+math.cos(g)*94,38+math.sin(g)*94
    ci(d,X,Y-2,30); g=math.radians(196); head_(d,6+math.cos(g)*94-2,38+math.sin(g)*94+4,math.pi/2+.1,42)
def carry(d):                                        # плечом вперёд, враг прижат к стене
    rc(d,98,-130,128,130); [pg(d,[(98,y),(128,y-22),(128,y-10),(98,y+12)],0) for y in range(-104,140,44)]
    ci(d,50,0,42); ci(d,50,0,24,0); pg(d,[(-4,-52),(-4,52),(-52,92),(-30,0),(-52,-92)]); [ln(d,[(-128+abs(y)*.3,y),(-64,y)],14) for y in(-46,0,46)]
def kick(d):                                         # сапог бьёт по ядру
    pg(d,[(-96,-128),(-26,-128),(-22,-8),(44,26),(62,52),(62,84),(-92,84),(-104,40)]); rc(d,-110,92,68,112); rc(d,-102,-108,-22,-94,0); ln(d,[(-20,8),(-48,26)],8,0); ln(d,[(2,20),(-22,40)],8,0)
    iron(d,104,34,36); [ln(d,[(64+q*22,-26-q*12),(84+q*16,-64-q*16)],10) for q in(0,1)]
def tar(d):                                          # лужа с потёками и пузырями
    pts=[]
    for i in range(72): a=math.tau*i/72; r=96+15*math.sin(a*3+.6)+11*math.sin(a*5+2); pts.append((math.cos(a)*r*1.22,math.sin(a)*r*.74+40))
    pg(d,pts); ci(d,-36,26,21,0); ci(d,-36,26,11); ci(d,38,62,14,0); ci(d,58,16,9,0); arc(d,86,196,250,9,4,48,0)
    for x,y,s in((-58,-92,25),(12,-116,20),(68,-80,16)): ci(d,x,y,s); pg(d,[(x-s*.86,y-s*.5),(x,y-s*2.0),(x+s*.86,y-s*.5)])
def frost(d):                                        # снежинка из шести лучей
    for k in range(6):
        g=math.radians(k*60-90); c,n=math.cos(g),math.sin(g); T=lambda r,o:(c*r-n*o,n*r+c*o); ln(d,[(0,0),T(136,0)],15)
        for r,o in((62,34),(98,27)): ln(d,[T(r+o*.8,-o),T(r,0),T(r+o*.8,o)],12)
    ci(d,0,0,27); ci(d,0,0,12,0)
def charge(d):                                       # мина и расходящийся хлопок
    ci(d,0,0,58); ci(d,0,0,44,0); ci(d,0,0,33); pg(d,[(-7,-26),(7,-26),(4,5),(-4,5)],0); ci(d,0,17,7,0)
    for k in range(8): g=math.radians(k*45); rc_=[(math.cos(g)*58-math.sin(g)*q*11,math.sin(g)*58+math.cos(g)*q*11) for q in(-1,1)]; e=[(math.cos(g)*76-math.sin(g)*q*9,math.sin(g)*76+math.cos(g)*q*9) for q in(1,-1)]; pg(d,rc_+e)
    for k in range(4): g=math.radians(k*90+45); head_(d,math.cos(g)*112,math.sin(g)*112,g,40)
    for k in range(4): arc(d,126,k*90-20,k*90+20,13)
def hatch(d):                                        # два люка, ядро входит в один и выходит из другого
    for x,y in((-72,64),(72,-64)): ci(d,x,y,66); ci(d,x,y,50,0); [ci(d,x+math.cos(a)*58,y+math.sin(a)*58,4.5,0) for a in[math.tau*k/8 for k in range(8)]]
    iron(d,-72,64,28); head_(d,72,-64,-math.pi/4,38); ln(d,[(54,-46),(72,-64)],16)
    ln(d,[(-20,18),(-8,7)],11); ln(d,[(6,-6),(20,-18)],11)
def drill(d):                                        # ядро прошло сквозь колонну
    rc(d,-32,-134,32,134); ln(d,[(-32,-70),(32,-70)],8,0); ln(d,[(-32,72),(32,72)],8,0); pg(d,[(-34,-30),(-10,-44),(6,-28),(34,-40),(34,40),(8,30),(-12,44),(-34,26)],0)
    for y in(-20,0,20): ln(d,[(-136+abs(y),y),(-44,y)],11)
    ln(d,[(-44,0),(50,0)],17); iron(d,92,0,42)
F=[bank,hook,triple,swap,mirror,wall,pulse,snare,decoy,chain,fire,zap,magnet,veil,mark,carry,kick,tar,frost,charge,hatch,drill]
sh=Image.new('L',(C*COLS,C*6),0)
for i,f in enumerate(F):
    im=Image.new('L',(B,B),0); f(ImageDraw.Draw(im)); sh.paste(im.resize((C-8,C-8),Image.LANCZOS),(i%COLS*C+4,i//COLS*C+4))
a=np.asarray(sh); Image.fromarray(np.dstack([np.full_like(a,255)]*3+[a])).save(OUT+'tricks.webp',method=6,exact=True,quality=90)
open(OUT+'tricks.webp.import','w').write('[remap]\n\nimporter="keep"\n')
