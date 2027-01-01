# Вещи новых способностей на полу: магнит, смола, мина, люк, метка, стойка завесы. Гравюра как в rich/trick, пишет rich/trick2.webp.      things.py
import os, math, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as D
OUT=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/rich/'; N=1536; C=512; Z=N/200
INK=np.array((22,20,21.));BONE=np.array((239,230,216.));PALE=np.array((214,236,236.));TEAL=np.array((86,190,190.));PITCH=np.array((34,30,36.)); YY,XX=np.mgrid[0:N,0:N].astype(np.float32)
def mask(f): im=Image.new('L',(N,N),0); f(ImageDraw.Draw(im)); return np.asarray(im)>127
q=lambda p:[(100*Z+x*Z,100*Z+y*Z) for x,y in p]
pg=lambda p,v=255:lambda d:d.polygon(q(p),fill=v)
ci=lambda x,y,r,v=255:lambda d:d.ellipse(q([(x-r,y-r),(x+r,y+r)]),fill=v)
rc=lambda x0,y0,x1,y1,r=0,v=255:lambda d:d.rounded_rectangle(q([(x0,y0),(x1,y1)]),r*Z,fill=v)
def many(*f): return lambda d:[g(d) for g in f]
class Art:
    def __init__(s): s.rgb=np.zeros((N,N,3),np.float32); s.a=np.zeros((N,N),bool)
    def add(s,f,col,bevel=7,dark=.30,per=3.1,ang=.9,deep=False):      # фаска ловит свет слева сверху, тень набрана штрихом
        m=mask(f); h=G(np.minimum(D(m)/Z,bevel),Z*.8); gy,gx=np.gradient(h); l=(gx+gy)*Z*.62*(1 if not deep else -1); wob=np.sin(XX*.011+YY*.017)*.08
        d=np.clip(dark+l*.62+wob,.03,.97); u=(XX*math.cos(ang)+YY*math.sin(ang))/Z/per; w=np.abs((u+.10*np.sin(YY/Z*.5))%1-.5)*2; ink=w<d
        edge=D(m)<1.5*Z; c=np.where((ink|edge)[...,None],INK,np.broadcast_to(col,(N,N,3))); s.rgb[m]=c[m]; s.a|=m; return s
    def flat(s,f,col): m=mask(f); s.rgb[m]=col; s.a|=m; return s
    def done(s):                                      # наружный чёрный кант и тонкая костяная кайма
        o=D(~s.a)/Z; out=np.zeros((N,N,4),np.float32); k=o<4.0; out[k,:3]=BONE; out[k,3]=255; k=o<2.4; out[k,:3]=INK; out[s.a,:3]=s.rgb[s.a]
        return Image.fromarray(out.clip(0,255).astype('u1')).resize((C-2,C-2),Image.LANCZOS)
ring=lambda r,n,f,o=0:many(*[f(math.cos(math.tau*k/n+o)*r,math.sin(math.tau*k/n+o)*r) for k in range(n)])
def magnet():
    a=Art(); a.add(ci(0,0,66),BONE,10,.42); a.add(ci(0,0,50),PALE,5,.62,ang=-.6,deep=True)
    u=many(ci(0,8,44),ci(0,8,18,0),rc(-20,-60,20,8,0,0)); m=lambda d:(u(d),d.rectangle(q([(-44,-50),(-18,8)]),fill=255),d.rectangle(q([(18,-50),(44,8)]),fill=255))
    a.add(m,BONE,9,.22); a.add(many(rc(-44,-50,-18,-30),rc(18,-50,44,-30)),TEAL,5,.25); [a.add(ci(x,y,5),BONE,3,.2) for x,y in((-56,20),(56,20),(0,62))]; return a.done()
def puddle():
    a=Art(); p=[]
    for i in range(160): t=math.tau*i/160; r=76+7*math.sin(t*3+.6)+5*math.sin(t*5+2)+3*math.sin(t*9); p.append((math.cos(t)*r,math.sin(t)*r))
    a.flat(pg(p),PITCH); a.add(pg([(x*.97,y*.97) for x,y in p]),np.array((104,98,112.)),9,.80,4.2)
    for x,y,r in((-30,-34,11),(26,-10,7),(-8,30,13),(44,34,6),(-52,12,6),(10,-52,5)): a.add(ci(x,y,r),np.array((150,146,158.)),4,.45,2.4)
    for t0,t1,r in((3.5,4.5,60),(3.7,4.2,49)):       # отсвет на глянце
        L=[(math.cos(t0+(t1-t0)*i/20)*r,math.sin(t0+(t1-t0)*i/20)*r) for i in range(21)]; a.flat(lambda d:d.line(q(L),fill=255,width=int(3*Z),joint='curve'),PALE*.8)
    return a.done()
def mine():
    a=Art(); a.add(ring(56,8,lambda x,y:ci(x,y,11)),PALE,5,.35); a.add(ci(0,0,56),BONE,11,.34); a.add(ci(0,0,36),PALE,6,.55,ang=-.6,deep=True)
    a.add(pg([(-36,-7),(36,-7),(36,7),(-36,7)]),BONE,4,.3); a.add(pg([(-7,-36),(7,-36),(7,36),(-7,36)]),BONE,4,.3); a.add(ci(0,0,17),TEAL,7,.28); return a.done()
def hatch():
    a=Art(); a.add(ci(0,0,82),BONE,8,.30); a.flat(ci(0,0,63),INK); a.add(ring(73,12,lambda x,y:ci(x,y,4.4)),TEAL,3,.2)
    for k in range(5): y=-44+k*22; w=math.sqrt(61**2-y*y)*.99; a.flat(rc(-w*.62,y+3,w*.62,y+6.5,1),np.array((58,76,80.)))      # скобы лестницы уходят вниз
    a.add(many(rc(-44,-62,-38,62),rc(38,-62,44,62)),np.array((110,136,140.)),2,.4); return a.done()
def mark():
    a=Art()
    for k in range(4):
        g=k*math.pi/2+math.pi/4; L=[(math.cos(g-.62+1.24*i/20)*r,math.sin(g-.62+1.24*i/20)*r) for r,o in((78,1),(60,-1)) for i in(range(21) if o>0 else range(20,-1,-1))]; a.add(pg(L),PALE,5,.34)
    a.add(ci(0,0,30),BONE,8,.3); a.add(ci(0,0,13),TEAL,6,.2); return a.done()
def post():
    a=Art(); a.add(rc(-40,-40,40,40,8),BONE,8,.32); a.add(ci(0,0,30),PALE,5,.55,deep=True); a.add(ci(0,0,18),TEAL,7,.25); a.add(ring(44,4,lambda x,y:ci(x,y,4.5),math.pi/4),PALE,3,.2); return a.done()
if __name__=='__main__':
    sh=Image.new('RGBA',(C*3,C*2),(0,0,0,0))
    for i,f in enumerate([magnet,puddle,mine,hatch,mark,post]): sh.paste(f(),(i%3*C+1,i//3*C+1))
    sh.save(OUT+'trick2.webp',quality=94,method=6,exact=True); open(OUT+'trick2.webp.import','w').write('[remap]\n\nimporter="keep"\n')
