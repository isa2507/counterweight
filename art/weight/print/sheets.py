# Полы, провалы, листы вещей и бойцов, мелочи и лица - всё печатью. Пишет прямо в assets/weight.
import sys, math, random, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as G
from ink import *; from stamps import head
import os; from cloth import pattern
R=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/'; W5=['gor','cop','ceh','dok','led']
mix=lambda a,b,t:tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3)); save=lambda a,p:Image.fromarray((a.clip(0,1)*255+.5).astype('u1')).save(p,quality=95,exact=True)
def grain(a,rng,k=.012,h=.0):
    n=G(rng.rand(*a.shape[:2]),1.2); n=(n-n.mean())/n.std(); b=G(rng.rand(*a.shape[:2]),26); b=(b-b.mean())/b.std(); return a*(1+n*k+b*.012)[...,None]
def floor(w):
    c=240; WW,HH=15*c,9*c; P=PAL[w]; f=P['f']; im=Image.new('RGB',(WW,HH),f); d=ImageDraw.Draw(im); r=random.Random(5); seam=mix(f,K,.52); soft=mix(f,K,.22); lite=mix(f,L,.13)
    if w=='dok':
        for y in range(27):
            x=-r.randint(0,400)
            while x<WW: n=r.randint(520,1100); d.rectangle([x,y*80,x+n,y*80+80],fill=mix(f,K if r.random()<.6 else L,r.random()*.07)); d.line([x,y*80,x,y*80+80],fill=seam,width=6); [d.ellipse([x+q-5,y*80+z-5,x+q+5,y*80+z+5],fill=seam) for q in(18,-18) for z in(20,60)]; x+=n
            d.line([0,y*80,WW,y*80],fill=seam,width=5 if y%3 else 7)
            for _ in range(5): a=r.randint(0,WW); z=y*80+r.randint(18,62); d.line([a,z,a+r.randint(60,200),z+r.randint(-3,3)],fill=soft,width=3)
    else:
        for y in range(9):
            for x in range(15): d.rectangle([x*c,y*c,x*c+c,y*c+c],fill=mix(f,K if r.random()<.55 else L,r.random()*.055))
        if w=='gor':                                 # базальт: трещины, в швах тлеет
            for x in range(16): p=[(x*c+r.randint(-5,5),y*60) for y in range(37)]; d.line(p,fill=K,width=15); d.line(p,fill=(112,34,20),width=4)
            for y in range(10): p=[(x*60,y*c+r.randint(-5,5)) for x in range(61)]; d.line(p,fill=K,width=15); d.line(p,fill=(112,34,20),width=4)
            for _ in range(34):
                x,y=r.randint(0,14)*c,r.randint(0,8)*c; a,b=r.choice([((0,r.randint(50,190)),(c,r.randint(50,190))),((r.randint(50,190),0),(r.randint(50,190),c))]); m=((a[0]+b[0])/2+r.randint(-40,40),(a[1]+b[1])/2+r.randint(-40,40)); d.line([(x+q[0],y+q[1]) for q in(a,m,b)],fill=K,width=8)
        else:
            for x in range(16): d.line([x*c,0,x*c,HH],fill=seam,width=8)
            for y in range(10): d.line([0,y*c,WW,y*c],fill=seam,width=8)
            for y in range(9):
                for x in range(15):
                    if w in('cop','ceh'): [d.ellipse([x*c+q-7,y*c+z-7,x*c+q+7,y*c+z+7],fill=seam) for q in(26,c-26) for z in(26,c-26)]
                    if w=='ceh' and r.random()<.16: [d.line([x*c+48+i*36,y*c+48+j*36,x*c+(66 if (i+j)%2 else 66)+i*36,y*c+(66 if (i+j)%2 else 30)+j*36],fill=soft,width=6) for i in range(5) for j in range(5)]
                    if w=='cop' and r.random()<.13: [d.line([x*c+46,y*c+q,x*c+c-46,y*c+q],fill=soft,width=10) for q in range(56,200,30)]
                    if w=='led' and r.random()<.24:
                        q=[(x*c+r.randint(20,60),y*c+r.randint(20,220))]
                        for _ in range(4): q.append((q[-1][0]+r.randint(26,52),q[-1][1]+r.randint(-44,44)))
                        d.line(q,fill=lite,width=6)
            if w=='cop': [d.line([0,q,WW,q],fill=mix(f,P['a'],.38),width=16) for q in(int(1.5*c),int(7.5*c))]
            if w=='ceh': [d.line([0,q,WW,q],fill=seam,width=9) for q in(2*c-34,2*c+34,7*c-34,7*c+34)]
    # знак арены, как трафарет по полу
    e=mix(f,K,.36); X,Y=WW/2,HH/2; g=Image.new('L',(WW,HH),0); D=ImageDraw.Draw(g); o=lambda r0,v:D.ellipse([X-r0,Y-r0,X+r0,Y+r0],fill=v); pl=lambda p,v=255:D.polygon([(X+a,Y+b) for a,b in p],fill=v)
    o(355,255); o(335,0)
    if w=='cop':
        for k in range(41): a=math.radians(-130+260*k/40); r0=230 if k%5==0 else 268; pl([(math.sin(a+s_)*q,-math.cos(a+s_)*q) for q,s_ in((r0,-.018),(312,-.018),(312,.018),(r0,.018))])
        a=.6; pl([(math.sin(a)*250,-math.cos(a)*250),(math.cos(a)*26,math.sin(a)*26),(-math.sin(a)*70,math.cos(a)*70),(-math.cos(a)*26,-math.sin(a)*26)]); o(44,255); o(18,0)
    if w=='dok':
        pl([(-20,-190),(20,-190),(20,240),(-20,240)]); pl([(-110,-120),(110,-120),(110,-84),(-110,-84)]); D.ellipse([X-52,Y-285,X+52,Y-181],fill=255); D.ellipse([X-26,Y-259,X+26,Y-207],fill=0); D.pieslice([X-220,Y-150,X+220,Y+270],20,160,fill=255); D.pieslice([X-176,Y-200,X+176,Y+196],16,164,fill=0); pl([(-20,60),(20,60),(20,250),(-20,250)])
        for q in(-1,1): pl([(q*250,60),(q*150,96),(q*214,190)])
    if w=='ceh':
        for k in range(12): a=math.tau*k/12; pl([(math.sin(a+s_)*q,-math.cos(a+s_)*q) for q,s_ in((210,-.15),(292,-.10),(292,.10),(210,.15))])
        o(228,255); o(160,0)
        for k in range(6): a=math.tau*k/6; pl([(math.sin(a+s_)*q,-math.cos(a+s_)*q) for q,s_ in((40,-.4),(175,-.09),(175,.09),(40,.4))])
        o(66,255); o(26,0)
    if w=='led': pl([(-235,-110),(110,-110),(270,-80),(110,-20),(60,0),(60,80),(130,150),(130,190),(-130,190),(-130,150),(-60,80),(-60,0),(-150,-20),(-235,-60)])
    if w=='gor':
        for k in range(8): a=math.tau*k/8; pl([(math.sin(a+s_)*q,-math.cos(a+s_)*q) for q,s_ in((130,-.24),(300,-.24),(300,.24),(130,.24))])
        o(86,255); o(40,0)
    m=np.asarray(g.resize((WW//2,HH//2),Image.BOX),np.float32)/255; a=np.asarray(im.resize((WW//2,HH//2),Image.BOX),np.float32); rng=np.random.RandomState(3)
    h=G(rng.rand(*m.shape),2.2); h=(h-h.mean())/h.std(); m=m*np.clip(1.9-h*1.0,0,1); a=a*(1-m[...,None])+np.array(e,np.float32)*m[...,None]
    Image.fromarray(grain(a,rng).clip(0,255).astype('u1')).save(R+'rich/pol_%d.webp'%W5.index(w),quality=95)
def deep(w):                                         # провал под плитой: спокойный, бесшовный
    N=1536; P=PAL[w]; b=mix(P['f'],K,.72) if w!='gor' else (24,17,19); im=Image.new('RGB',(N,N),b); d=ImageDraw.Draw(im); r=random.Random(9)
    def L_(p,col,wd): [d.line([(x+i*N,y+j*N) for x,y in p],fill=col,width=wd,joint='curve') for i in(-1,0,1) for j in(-1,0,1)]
    if w=='gor':
        for _ in range(26):
            x,y,a=r.random()*N,r.random()*N,r.random()*6.28; p=[(x,y)]
            for _ in range(9): a+=r.uniform(-.75,.75); x+=math.cos(a)*84; y+=math.sin(a)*84; p.append((x,y))
            L_(p,(120,34,16),r.choice([10,14,20])); L_(p,(196,66,24),5)
    elif w in('dok','led'):
        for _ in range(60 if w=='dok' else 26):
            x,y=r.random()*N,r.random()*N; n=r.randint(5,12)
            p=[(x+i*16,y+math.sin(i*1.05)*11) for i in range(n)] if w=='dok' else [(x+i*42,y+r.randint(-60,60)) for i in range(5)]; L_(p,mix(b,P['a'],.34),7)
    else:
        for k in range(0,N,96): L_([(k,0),(k+N,N)],mix(b,K,.45),12)
    im.resize((768,768),Image.BOX).save(R+'rich/ab_%d.webp'%W5.index(w),quality=95)
C9='block a b iron boiler trap hot post wall'.split(); import os
def kit(w):
    sh=np.zeros((960,960,4),np.float32)
    for i,c in enumerate(C9):
        src='k/%s_%s'%(w,c)
        if not os.path.exists(SP+src+'_c.png'):
            if c!='boiler': continue
            src='k/ceh_boiler'
        q=print_(src,PAL[w],320,cols=dict(hot=(196,62,26)) if c=='boiler' else None)
        if w=='led' and c=='post':                   # лёд на полу: светлая гладь с бликами
            im=Image.new('RGBA',(640,640),(0,0,0,0)); d=ImageDraw.Draw(im); d.rectangle([110,110,530,530],fill=(112,164,184,255))
            for x,y,n in((170,330,150),(200,360,150),(330,250,90),(380,440,70)): d.line([x,y,x+n,y-n],fill=(168,206,216,255),width=11)
            d.line([(300,470),(340,430),(352,380),(400,352)],fill=(70,116,138,255),width=5); q=np.asarray(im.resize((320,320),Image.LANCZOS),np.float32)/255
        sh[i//3*320:i//3*320+320,i%3*320:i%3*320+320]=q
    save(sh,R+'rich/kit_%d.webp'%W5.index(w))
MANC=dict(d=L,k=K,t=(196,150,104),a=(206,140,96),l=(250,240,216)); T=lambda n,o,**k:print_('t/'+n,None,o,cols=MANC if n!='t_tail' else dict(t=L,d=L,l=L,a=L),depth=420,**k)
def arm(z=346):                                      # рука: чёрный рукав, костяной манжет, кулак из четырёх пальцев
    im=Image.new('RGBA',(z*4,z*4),(0,0,0,0)); d=ImageDraw.Draw(im); s=z*4/3.2/100; q=lambda *p:[(160+v)*s for v in p]; I=(*K,255); B=(*L,255)
    d.rounded_rectangle(q(-47,-25,14,25),14*s,fill=B); d.rounded_rectangle(q(4,-33,58,33),19*s,fill=B)
    d.rounded_rectangle(q(-44,-22,14,22),11*s,fill=I); d.polygon(q(-36,-15,-6,-16,-6,-10,-34,-9),fill=B); d.rounded_rectangle(q(7,-30,55,30),16*s,fill=I)
    d.rounded_rectangle(q(-4,-24,11,24),5*s,fill=I); d.rounded_rectangle(q(-1,-21,8,21),4*s,fill=B)
    for y in(-26,-12.5,1,14.5): d.rounded_rectangle(q(30,y,51,y+11),5*s,fill=B); d.rounded_rectangle(q(12,y+1,27,y+10),4*s,fill=B)
    return np.asarray(im.resize((z,z),Image.LANCZOS),np.float32)/255
def men():
    C=384; sh=np.zeros((C*8,C*4,4),np.float32); z=346
    def lay(i,a): o=(C-a.shape[0])//2; sh[i//4*C+o:i//4*C+o+a.shape[0],i%4*C+o:i%4*C+o+a.shape[1]]=a
    B=dict(iron=.74,per=12,line=1.7,knock=4.2); H_=dict(dk=1.06,per=14,line=2.4,knock=0)
    for i,n in enumerate(['t_hero','t_hero2','t_hero2']): lay(i,np.rot90(T(n,z,**B),1))
    lay(3,arm())
    lay(4,np.rot90(T('t_tail',z,dk=1.05,per=16,line=2.6,knock=0),1))
    for k in range(9): lay(5+k,np.rot90(T('h%d'%k,z,**H_),1))
    for i in range(5): lay(14+i,T('b%d'%i,328,iron=.84,per=15,line=2.2,knock=5))
    for i,n in enumerate(['t_stoker','t_chainer','t_boiler','t_smith']): lay(19+i,np.rot90(T(n,z,**B),1))
    tail=np.rot90(T('t_tail',z,dk=1.05,per=16,line=2.6,knock=0),1); ys,xs=np.where(tail[...,3]>.5); yy,xx=np.mgrid[0:z,0:z].astype(np.float32); u=(yy-ys.min())/(ys.max()-ys.min()); v=(xx-xs.min())/(xs.max()-xs.min())
    for n in range(1,8):                             # узоры накидок тёмной краской: цвет ткани в бою говорит, кто это, и меняться не должен
        q=tail.copy(); m=pattern(n,u,v,(xs.max()-xs.min())/(ys.max()-ys.min()))&(q[...,:3].min(-1)>.5); q[m,:3]*=.34; lay(22+n,q)
    save(sh,R+'rich/men.webp')
def small():                                         # лица наверху и общий лист мелочей
    N=['Рогатый','Решётка','Колокол','Клин','Вентиль','Шип','Шестерня','Наковальня','Якорь']; w=Image.new('RGBA',(1728,192),(0,0,0,0))
    for i,n in enumerate(N):
        m=np.asarray(head(n)); a=np.zeros((1024,1024,4),np.uint8); yy,xx=np.mgrid[0:1024,0:1024]; disc=(xx-512)**2+(yy-512)**2<505**2; a[disc]=(*L,255); z=np.asarray(Image.fromarray(m).resize((760,760),Image.LANCZOS)); q=np.zeros((1024,1024),np.uint8); q[132:892,132:892]=z; a[(q>60)&(q<190)&disc]=(*K,255); a[(q>=190)&disc]=(*L,255); w.paste(Image.fromarray(a).resize((192,192),Image.LANCZOS),(i*192,0))
    w.save(R+'rich/heads.webp',quality=95,exact=True)
    at=Image.open(R+'atlas.webp').convert('RGBA'); A=4
    def cell(k,fn):
        im=Image.new('RGBA',(320*A//2*1,)*2,(0,0,0,0)); s=im.width/320; d=ImageDraw.Draw(im); fn(d,lambda *p:[(160+x)*s if i%2==0 else (160+x)*s for i,x in enumerate(p)],s); im=im.resize((320,320),Image.LANCZOS); at.paste(im,(k%7*320,k//7*320))
    def arr(k,a,z):                                   # вписать отпечаток размером z в клетку
        im=Image.new('RGBA',(320,320),(0,0,0,0)); q=Image.fromarray((a*255).astype('u1')); im.paste(q,((320-q.width)//2,(320-q.height)//2)); at.paste(im,(k%7*320,k//7*320))
    ink=(*K,255); bone=(*L,255); red=(206,38,24,255)
    cell(0,lambda d,p,s:d.ellipse(p(-84,-84,84,84),fill=(12,9,11,92)))
    cell(27,lambda d,p,s:d.polygon(p(-104,-88,92,-104,150,-46,150,150,-46,150,-104,92),fill=(12,9,11,92)))
    def cloud(d,p,s):                                # дым - растр: точки гуще к середине, без полупрозрачных пятен
        for y in range(-12,13):
            for x in range(-12,13):
                X,Y=(x+y)*7.4,(x-y)*7.4; v=max(1-math.hypot(X-a_,Y-b_)/r_ for a_,b_,r_ in((-30,-34,62),(30,-20,60),(6,34,66),(-52,16,48),(56,30,44)))
                if v>0: r=min(8.6,2.0+12*v); d.ellipse(p(X-r,Y-r,X+r,Y+r),fill=(255,255,255,255))
    cell(16,cloud)
    cell(17,lambda d,p,s:(d.polygon(p(-60,-26,0,-42,62,-2,26,40,-46,30),fill=ink),d.polygon(p(-48,-18,0,-30,48,-2,20,28,-38,20),fill=(255,255,255,255))))
    cell(37,lambda d,p,s:(d.polygon(p(-88,-22,60,-26,92,2,56,26,-84,18),fill=ink),d.polygon(p(-76,-12,54,-16,74,2,50,15,-74,8),fill=(255,255,255,255))))
    def badge(fn,ring=bone):
        def q(d,p,s): d.ellipse(p(-86,-86,86,86),fill=ink); d.ellipse(p(-78,-78,78,78),fill=ring); d.ellipse(p(-67,-67,67,67),fill=ink); fn(d,p,s)
        return q
    chev=lambda d,p,s:[d.polygon(p(x,-34,x+16,-34,x+40,0,x+16,34,x,34,x+22,0),fill=bone) for x in(-48,-20,8)]
    fire=lambda d,p,s:(d.polygon(p(0,-54,18,-24,34,-6,34,22,18,44,-18,44,-34,22,-34,-2,-18,-10,-14,-30),fill=(255,122,40,255)),d.polygon(p(0,-6,14,14,12,36,-12,36,-14,16),fill=ink))
    shield=lambda d,p,s:(d.polygon(p(0,-50,42,-34,38,14,0,50,-38,14,-42,-34),fill=bone),d.polygon(p(0,-38,0,38,-28,8,-31,-26),fill=ink))
    plus=lambda d,p,s:(d.rectangle(p(-13,-42,13,42),fill=bone),d.rectangle(p(-42,-13,42,13),fill=bone))
    def lk(d,p,s): [(d.ellipse(p(x-24,x-24,x+24,x+24),outline=bone,width=int(12*s))) for x in(-26,0,26)]
    for k,f in((19,chev),(20,fire),(21,plus),(34,lk),(35,shield)): cell(k,badge(f))
    ram=lambda d,p,s:(d.polygon(p(-10,-40,52,0,-10,40,8,0),fill=bone),[d.rectangle(p(-52,y-5,-16,y+5),fill=bone) for y in(-20,0,20)])
    boom=lambda d,p,s:(d.polygon([q for k in range(16) for q in((160+math.cos(math.tau*k/16)*(54 if k%2 else 26))*s,(160+math.sin(math.tau*k/16)*(54 if k%2 else 26))*s)],fill=bone),d.ellipse(p(-12,-12,12,12),fill=ink))
    zig=lambda d,p,s:d.line(p(-30,-44,30,-16,-28,12,30,44),fill=bone,width=int(14*s))
    for k,f in((70,ram),(71,boom),(72,zig)): cell(k,badge(f,(224,96,38,255)))
    for k,n in((10,0),(47,1),(48,2),(49,3),(50,4)): arr(k,np.rot90(T('b%d'%n,168,iron=.84,per=10,line=1.5,knock=4),1),168)
    for k,n in((3,0),(4,1),(5,2),(6,3),(42,4),(43,5),(44,6),(45,7),(46,8)): arr(k,np.rot90(T('h%d'%n,250,dk=.8,per=8,line=1.4),1),250)
    arr(57,np.rot90(T('t_pad',230,iron=.7,per=8,line=1.4,knock=3),1),230); [arr(k,np.rot90(T('t_hero',250,iron=.74,per=9,line=1.4,knock=3),1),250) for k in(1,55,56)]
    def hand(d,p,s):                                 # перехват: раскрытая железная рука
        for x,t in((-34,-34),(-12,-50),(10,-48),(32,-36)): d.rounded_rectangle(p(x-9,t,x+9,24),8*s,fill=bone)
        d.rounded_rectangle(p(-43,-2,41,46),12*s,fill=bone); d.line(p(36,34,62,4),fill=bone,width=int(19*s)); d.rectangle(p(-34,54,32,66),fill=bone)
        for x in(-23,-1,21): d.line(p(x,-30,x,8),fill=ink,width=int(5*s))
    cell(36,hand)
    arr(2,np.rot90(T('t_arm',230,dk=.8,per=8,line=1.4),1),230)
    arr(52,print_('k/dok_iron',dict(f=(0,0,0),t=(224,170,62),a=(236,226,203),d=(90,56,24)),320),320); arr(51,print_('k/gor_iron',dict(f=(0,0,0),t=(120,116,112),a=(150,146,140),d=(60,56,58)),320),320); arr(32,print_('k/ceh_boiler',PAL['ceh'],320),320)
    for k in(7,8,9):                                 # пластины и заклёпки: плоский цвет в чёрном контуре
        c=at.crop((k%7*320,k//7*320,k%7*320+320,k//7*320+320)); m=np.asarray(c)[...,3]>110
        if k==9: continue
        i_=E(m)>5; q=np.zeros((320,320,4),np.uint8); q[m]=(*K,255); q[i_]=(255,255,255,255); im=Image.fromarray(q); at.paste(im,(k%7*320,k//7*320))
    def star(n,a,b,seed,col): 
        r=random.Random(seed); return [q for k in range(n*2) for q in(math.cos(math.pi*k/n)*(a*r.uniform(.72,1) if k%2==0 else b),math.sin(math.pi*k/n)*(a*r.uniform(.72,1) if k%2==0 else b))]
    cell(61,lambda d,p,s:d.polygon(p(*star(11,150,52,4,0)),fill=(255,255,255,255)))
    cell(24,lambda d,p,s:d.ellipse(p(-56,-56,56,56),fill=(255,255,255,255)))
    cell(14,lambda d,p,s:d.polygon(p(-150,0,60,-11,140,0,60,11),fill=(255,255,255,255)))
    # свет: растр из точек, как в печати, вместо мягкого пятна
    yy,xx=np.mgrid[0:640,0:640].astype(np.float32); r=np.hypot(xx-320,yy-320)/300; g=np.clip(1-r,0,1)**1.4; u,v=(xx+yy)/1.414,(xx-yy)/1.414; c=22; du=(u%c)-c/2; dv=(v%c)-c/2; dot=(np.hypot(du,dv)<c*.62*np.sqrt(g)).astype(np.float32); q=np.zeros((640,640,4),np.float32); q[...,:3]=1; q[...,3]=dot*(.35+.65*g); at.paste(Image.fromarray((q*255).astype('u1')).resize((320,320),Image.LANCZOS),(13%7*320,13//7*320))
    at.save(R+'atlas.webp',quality=95,exact=True)
def epic():                                           # великан: тот же чёрный чугун со светом полосами, что у бойцов, медь и жар топки
    B=dict(iron=.70,per=13,line=2.0,knock=5,cols=dict(MANC,a=(188,112,74),k=(24,20,22)),depth=420); C=640; sh=np.zeros((C*2,C*3,4),np.float32)
    for i,(n,z) in enumerate((('gi_body',620),('gi_body2',620),('gi_head',420),('gi_arm',560),('gi_foot',420),('gi_ball',420))):
        a=np.rot90(print_('e/'+n,None,z,**B),1); o=(C-z)//2; sh[i//3*C+o:i//3*C+o+z,i%3*C+o:i%3*C+o+z]=a
    save(sh,R+'rich/giant.webp')
    def strip(name,pal,rows,W,H,**k):                # вещи события на одном листе: rows - (снимок, x, y, высота)
        sh=np.zeros((H,W,4),np.float32)
        for n,x,y,h,*m in rows: a=print_('e/'+n,PAL[pal],h,**(m[0] if m else k)); sh[y:y+a.shape[0],x:x+a.shape[1]]=a
        save(sh,R+'rich/%s.webp'%name)
    strip('omen_3','dok',(('ep_box',0,0,512,dict(iron=.60,per=11,line=1.8,knock=3,cols=dict(d=(226,214,182),t=(226,214,182),a=(196,170,112),k=(24,24,24)),depth=420)),('ep_hook',0,512,512)),768,1024,per=9)
    strip('omen_2','ceh',(('ep_loco',0,0,512,dict(iron=.62,per=11,line=1.8,knock=4,cols=dict(d=(206,192,152),t=(206,192,152),a=(198,164,78),k=(24,20,22)),depth=420)),('ep_wagon',0,512,512,dict(iron=.60,per=11,line=1.8,knock=4,cols=dict(d=(206,192,152),a=(198,164,78),k=(24,20,22)),depth=420)),('ep_rail',1024,512,512)),1280,1024,per=9)
    strip('omen_0','gor',(('ep_lava',0,0,960),),960,960)
    strip('omen_1','cop',(('ep_pipe',0,0,320),('ep_pipe2',320,0,320)),640,320)
def trick():                                          # вещи способностей: чёрное железо, кость и холодная медь
    B=dict(iron=.66,per=12,line=1.9,knock=5,cols=dict(MANC,a=(126,208,204),l=(226,240,238),k=(24,20,22)),depth=420); C=512; sh=np.zeros((C*2,C*3,4),np.float32)
    for i,(n,z) in enumerate((('tr_hook',500),('tr_snare',500),('tr_snap',500),('tr_slab',500),('tr_clasp',500),('tr_mirror',500))):
        a=np.rot90(print_('e/'+n,None,z,**dict(B,iron=.84 if n in('tr_slab','tr_clasp') else .66)),1); o=(C-z)//2; sh[i//3*C+o:i//3*C+o+z,i%3*C+o:i%3*C+o+z]=a
    save(sh,R+'rich/trick.webp')
w=sys.argv[1]
{'men':men,'small':small,'epic':epic,'trick':trick}[w]() if w in('men','small','epic','trick') else (floor(w),deep(w),kit(w))
