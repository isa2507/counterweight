# Гербы лиг: медная, портовая, механическая, полярная, обсидиановая и «Легенда». Своя форма края у каждой: чем выше, тем острее.      crests.py
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/poster/'; C=384; B=1536; Q=B/300; T=math.tau
INK=(22,20,21,255); BONE=(236,226,203,255); RED=(206,38,24,255)
HUE=[(203,127,96),(95,157,139),(199,159,73),(108,164,184),(226,92,38),(206,38,24)]
P=lambda pts:[(150*Q+x*Q,150*Q+y*Q) for x,y in pts]
def edge(k,a,r):                                     # радиус края под углом a
    if k==0: return r
    if k==1: return r*(1+.030*math.cos(a*20))
    if k==2: return r*(1.03 if math.cos(a*14)>-.1 else .92)
    if k==3: q=a%(T/6)-T/12; return r*.97*math.cos(T/12)/math.cos(q)*1.10
    if k==4: q=(a/(T/10))%1; return r*(.90+.17*abs(q*2-1)**1.2)
    q=(a/(T/16)+.5)%1; return r*(.90+.16*(1-abs(q*2-1)))
def rim(d,k,r,f): d.polygon(P([(math.cos(a)*edge(k,a,r),math.sin(a)*edge(k,a,r)) for a in [i*T/1440-math.pi/2 for i in range(1440)]]),fill=f)
def ci(d,x,y,r,f): d.ellipse(P([(x-r,y-r),(x+r,y+r)]),fill=f)
def pg(d,p,f): d.polygon(P(p),fill=f)
def ln(d,p,w,f):
    d.line(P(p),fill=f,width=int(w*Q),joint='curve')
    for x,y in (p[0],p[-1]): ci(d,x,y,w/2,f)
def sh(fn):                                          # знак: чёрный контур, потом кость
    def go(d,f,g): fn(d,g,f)
    return go
def boiler(d,g,f):                                   # котёл с огнём под ним
    pg(d,[(-62,-44),(62,-44),(70,6),(52,40),(-52,40),(-70,6)],f); d.rounded_rectangle(P([(-76,-60),(76,-40)]),6*Q,fill=f); d.rounded_rectangle(P([(-18,-84),(18,-58)]),5*Q,fill=f)
    for x in (-52,-26,0,26,52): ci(d,x,-26,5,g)
    pg(d,[(-46,0),(46,0),(38,22),(-38,22)],g)
    for x in (-24,-8,8,24): d.rectangle(P([(x-3,0),(x+3,22)]),fill=f)
    for x,h in ((-36,26),(0,40),(36,26)): pg(d,[(x-15,82),(x-12,64),(x,82-h),(x+12,64),(x+15,82),(x,90)],f)
def anchor(d,g,f):
    ln(d,[(0,-44),(0,72)],17,f); ln(d,[(-38,-26),(38,-26)],14,f); ci(d,0,-64,22,f); ci(d,0,-64,10,g)
    p=[(math.cos(a)*70,math.sin(a)*70+4) for a in np.linspace(.18*math.pi,.82*math.pi,40)]; ln(d,p,17,f)
    for q in (-1,1): pg(d,[(q*82,12),(q*76,66),(q*34,42)],f)
def gear(d,g,f):
    pts=[(math.cos(a)*(84 if math.cos(a*9)>0 else 64),math.sin(a)*(84 if math.cos(a*9)>0 else 64)) for a in np.linspace(0,T,720)]; pg(d,pts,f); ci(d,0,0,46,g)
    for k in range(3): a=k*T/6; ln(d,[(-math.cos(a)*48,-math.sin(a)*48),(math.cos(a)*48,math.sin(a)*48)],14,f)
    ci(d,0,0,20,f); ci(d,0,0,9,g)
def flake(d,g,f):
    for k in range(6):
        a=k*T/6-math.pi/2; c,s=math.cos(a),math.sin(a); ln(d,[(0,0),(c*84,s*84)],13,f)
        for r,l in ((34,24),(58,20)):
            for q in (-1,1): b=a+q*.95; ln(d,[(c*r,s*r),(c*r+math.cos(b)*l,s*r+math.sin(b)*l)],10,f)
    ci(d,0,0,18,f); ci(d,0,0,8,g)
def shard(d,g,f):
    for p,m in (([(-4,-92),(34,-40),(26,70),(-24,78),(-36,-30)],[(-4,-92),(0,-26),(-24,78)]),([(56,-46),(78,-8),(66,66),(38,72),(40,-16)],[(56,-46),(58,-4),(38,72)]),([(-58,-32),(-42,-4),(-38,72),(-70,64),(-80,0)],[(-58,-32),(-62,2),(-38,72)])):
        pg(d,p,f); ln(d,m,5,g); ln(d,[m[1],p[1]],5,g)
def crown(d,g,f):
    pg(d,[(-78,-42),(-42,-4),(0,-76),(42,-4),(78,-42),(62,46),(-62,46)],f); d.rounded_rectangle(P([(-64,54),(64,76)]),5*Q,fill=f)
    for x,y in ((-78,-48),(0,-82),(78,-48)): ci(d,x,y,12,f)
    for x in (-34,0,34): pg(d,[(x,8),(x+11,24),(x,40),(x-11,24)],g)
sheet=Image.new('RGBA',(C*3,C*2)); rng=np.random.default_rng(5)
for k,fn in enumerate((boiler,anchor,gear,flake,shard,crown)):
    im=Image.new('RGBA',(B,B)); d=ImageDraw.Draw(im); hue=HUE[k]+(255,); dark=tuple(int(v*.50) for v in HUE[k])+(255,)
    m=Image.new('L',(B//4,B//4)); e=ImageDraw.Draw(m); e.polygon([(x/4,y/4) for x,y in P([(math.cos(a)*edge(k,a,122),math.sin(a)*edge(k,a,122)) for a in [i*T/1440-math.pi/2 for i in range(1440)]])],fill=255)
    for n,c in ((39,BONE),(27,INK),(1,hue)): im.paste(Image.new('RGBA',(B,B),c),(0,0),(m.filter(ImageFilter.MaxFilter(n)) if n>1 else m).resize((B,B),3))
    ci(d,0,0,106,INK); ci(d,0,0,101,hue)
    lay=Image.new('RGBA',(B,B)); e=ImageDraw.Draw(lay)    # тень справа снизу штрихом, как на бойцах
    for i in range(-30,31): x=i*9.5; e.line(P([(x-150,150),(x+150,-150)]),fill=INK,width=int(3.2*Q))
    m=Image.new('L',(B,B)); f=ImageDraw.Draw(m); f.ellipse(P([(-101,-101),(101,101)]),fill=255); f.ellipse(P([(-128,-134),(80,74)]),fill=0); im.paste(lay,(0,0),Image.composite(lay.getchannel('A'),Image.new('L',(B,B)),m))
    for i in range(24 if k!=3 else 12):                # заклёпки по ободу
        a=(i+.5)*T/(24 if k!=3 else 12); ci(d,math.cos(a)*114,math.sin(a)*114,3.6,INK)
    mark=Image.new('L',(B,B)); fn(ImageDraw.Draw(mark),0,255)
    fat=mark.resize((B//4,B//4)).filter(ImageFilter.MaxFilter(11)).resize((B,B),3); im.paste(Image.new('RGBA',(B,B),INK),(0,0),fat); im.paste(Image.new('RGBA',(B,B),BONE),(0,0),mark)
    sheet.paste(im.resize((C-8,C-8),3),(k%3*C+4,k//3*C+4))
sheet.save(OUT+'crests.webp',quality=90,method=6)
