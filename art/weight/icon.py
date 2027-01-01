# icon.py папка : варианты значка из рисунков игры (шлем Пилы, его ядро, цепь, красный круг «Афиши»)
import sys, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
P='assets/weight/poster/'; N=2048; INK=(20,17,18); RED=(214,38,26); BONE=(236,224,196); DARK=(44,38,42)
def ld(n): return Image.open(P+n+'.webp').convert('RGBA')
def tight(im): return im.crop(im.getchannel('A').point(lambda a:255 if a>40 else 0).getbbox())
def put(bg,im,cx,cy,w,rot=0,line=26,shade=True):
    im=tight(im); im=im.resize((int(w),int(w*im.height/im.width)),Image.LANCZOS)
    im=Image.composite(im,Image.new('RGBA',im.size,(0,0,0,0)),im.getchannel('A').point(lambda a:255 if a>127 else 0).filter(ImageFilter.GaussianBlur(1)))
    lay=Image.new('RGBA',(N,N),(0,0,0,0)); im=im.rotate(rot,Image.BICUBIC,expand=True); lay.paste(im,(int(cx-im.width/2),int(cy-im.height/2)),im)
    a=lay.getchannel('A'); fat=a.filter(ImageFilter.GaussianBlur(line/2)).point(lambda v:255 if v>6 else 0).filter(ImageFilter.GaussianBlur(2))
    if shade:
        sh=Image.new('L',(N,N),0); sh.paste(fat,(44,54)); bg.paste(INK,(0,0),sh.point(lambda v:int(v*.55)))
    bg.paste(INK,(0,0),fat); bg.paste(lay,(0,0),a)
def chain(bg,pts,w):
    d=ImageDraw.Draw(bg); L=[0]
    for a,b in zip(pts,pts[1:]): L.append(L[-1]+math.dist(a,b))
    n=max(2,int(L[-1]/(w*1.15)))
    for k in range(n+1):
        s=L[-1]*k/n; x=np.interp(s,L,[p[0] for p in pts]); y=np.interp(s,L,[p[1] for p in pts]); x2=np.interp(min(s+5,L[-1]),L,[p[0] for p in pts]); y2=np.interp(min(s+5,L[-1]),L,[p[1] for p in pts]); x1=np.interp(max(s-5,0),L,[p[0] for p in pts]); y1=np.interp(max(s-5,0),L,[p[1] for p in pts])
        g=math.degrees(math.atan2(y2-y1,x2-x1)); S=int(w*2.4); t=Image.new('RGBA',(S,S),(0,0,0,0)); e=ImageDraw.Draw(t); c=S/2; flat=k%2
        h=w*(.20 if flat else .52); l=w*.86
        e.rounded_rectangle([c-l-14,c-h-14,c+l+14,c+h+14],radius=h+14,fill=INK+(255,)); e.rounded_rectangle([c-l,c-h,c+l,c+h],radius=h,fill=(BONE if not flat else (168,158,140))+(255,))
        if not flat: e.rounded_rectangle([c-l+w*.25,c-h+w*.25,c+l-w*.25,c+h-w*.25],radius=max(4,h-w*.25),fill=INK+(255,))
        t=t.rotate(-g,Image.BICUBIC); bg.paste(t,(int(x-c),int(y-c)),t)
def base(back,disc=None):
    im=Image.new('RGB',(N,N),back); d=ImageDraw.Draw(im)
    if disc: d.ellipse([N*.07,N*.07,N*.93,N*.93],fill=disc)
    return im
def rays(im,c):
    d=ImageDraw.Draw(im)
    for k in range(16): a=k*math.tau/16; d.polygon([(N/2,N/2)]+[(N/2+2*N*math.cos(a+q),N/2+2*N*math.sin(a+q)) for q in(0,math.tau/32)],fill=c)
def arc(r,a0,a1,cx=N/2,cy=N/2): return [(cx+r*math.cos(math.radians(a0+(a1-a0)*i/80)),cy+r*math.sin(math.radians(a0+(a1-a0)*i/80))) for i in range(81)]
def ball(n): s=Image.open(P+'shots.webp').convert('RGBA'); w,h=s.width//4,s.height//3; return s.crop((n%4*w,n//4*h,n%4*w+w,n//4*h+h))
hero=ld('hero_saw'); 
if __name__=='__main__':
    out=sys.argv[1]; print('герой',hero.size,tight(hero).size)
    t=tight(hero)
    a=base(RED); rays(a,(190,30,22)); put(a,t,N*.505,N*.80,N*1.46,-6); a.save(out+'/ico_a.png')
    b=base(DARK,RED); chain(b,arc(N*.40,150,395),120); put(b,ball(3),N*.5,N*.5,N*.60); b.save(out+'/ico_b.png')
    c=base(RED); rays(c,(190,30,22)); chain(c,[(N*.55+(N*.62)*u,N*.52-N*.62*u+N*.10*math.sin(u*3.1)) for u in np.linspace(0,1,80)],130); put(c,ball(3),N*.44,N*.58,N*.74); c.save(out+'/ico_c.png')
    w=Image.new('RGB',(1560,640),(60,62,68))
    for k,n in enumerate('abc'):
        i=Image.open(out+'/ico_%s.png'%n); x=20+k*515; m=Image.new('L',(480,480),0); ImageDraw.Draw(m).rounded_rectangle([0,0,479,479],radius=106,fill=255); w.paste(i.resize((480,480),Image.LANCZOS),(x,10),m)
        for s,dx in((96,0),(64,120),(32,210),(16,270)): m2=m.resize((s,s)); w.paste(i.resize((s,s),Image.LANCZOS),(x+dx,520),m2)
    w.save(out+'/icons.png')
