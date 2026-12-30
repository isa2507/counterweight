# Сложить нарисованное в игру: assets/weight/menu/*.webp. Холст меню 1280x720, картинки вдвое крупнее.
import os, sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter as G, map_coordinates
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; O=HERE+'out/'; R=os.path.abspath(HERE+'../../..')+'/'
A=R+'assets/weight/menu/'; ART=R+'art/weight/gpt/'; KEEP='[remap]\n\nimporter="keep"\n'
def L(p): return Image.open(p).convert('RGBA')
def clean(im):                                    # под прозрачным оставить цвет соседей: без тёмной каймы при уменьшении
    a=np.asarray(im).astype(float); al=a[...,3:]/255; c=a[...,:3]*al; w=al.copy()
    for s in(2,6): c2=np.stack([G(c[...,k],s) for k in range(3)],-1); w2=G(w[...,0],s)[...,None]; fill=c2/(w2+1e-6); a[...,:3]=np.where((al<.02)&(w2>1e-4),fill,a[...,:3])
    return Image.fromarray(np.clip(a,0,255).astype(np.uint8))
def save(im,name,q=90):
    im.save(A+name+'.webp',quality=q,method=6,exact=True,alpha_quality=95); open(A+name+'.webp.import','w').write(KEEP); print(name,im.size,os.path.getsize(A+name+'.webp')//1024,'КБ')
# боец
for n in('steel','kit'): save(clean(L(O+'hero_%s.png'%n)),'body_'+n)
names=['geroy','reshetka','kolokol','klin','ventil','ship','shesternya','nakovalnya','yakor']; C=512
bust=Image.new('RGBA',(C*3,C*3)); eyes=Image.new('RGBA',(C*3//4,C*3//4)); slits=[]
for i,n in enumerate(names):
    f=L(ART+n+'.webp'); a=np.asarray(f).copy(); y=np.arange(1024)[:,None]; a[...,3]=(a[...,3]*np.clip((1023-y)/45,0,1)).astype(np.uint8); f=Image.fromarray(a)
    bust.paste(clean(f.resize((C,C),Image.LANCZOS)),(i%3*C,i//3*C))
    c=np.asarray(f).astype(float); hot=(c[...,0]>248)&(c[...,1]>205)&(c[...,2]>120)&(c[...,3]>250); hot[:180]&=False; hot[620:]=False; m=hot.astype(float)      # горящие прорези
    g=G(m,7)*.9+G(m,26)*1.5; g=np.clip(g,0,1); s=np.asarray(Image.fromarray((g*255).astype(np.uint8)).resize((C//4,C//4),Image.LANCZOS)); e=np.zeros((C//4,C//4,4),np.uint8); e[...,:3]=(255,150,70); e[...,3]=s; eyes.paste(Image.fromarray(e),(i%3*C//4,i//3*C//4)); ys,xs=np.nonzero(hot); slits.append((round(xs.mean()/1024,3),round(ys.mean()/1024,3)))
heads=Image.new('RGBA',(256*9,256)); yy,xx=np.mgrid[0:1024,0:1024]/1024.0      # головы для списков: шлем целиком, плечи растворяются
hm=1-np.clip((np.hypot((xx-.49)*1.02,np.maximum(0,yy-.42))-.262)/.075,0,1); hm=np.where(yy<.42,1,hm*hm*(3-2*hm))
for i,n in enumerate(names): a=np.asarray(L(ART+n+'.webp')).copy(); a[...,3]=(a[...,3]*hm).astype(np.uint8); heads.paste(clean(Image.fromarray(a).crop((128,0,876,748)).resize((256,256),Image.LANCZOS)),(i*256,0))
save(heads,'heads',90); save(bust,'busts',91); save(eyes,'eyes',90); print('прорези',slits)
# площадка, плиты, предметы на них
save(clean(L(O+'q_plate.png')),'plate')
for k in range(8): save(clean(L(O+'q_slab%d.png'%k)),'slab_%d'%k,88)
cups=Image.new('RGBA',(384*5,384))
for k,n in enumerate(['01-dvor','02-dok','03-ceh','04-led','05-gorn']): cups.paste(clean(L(ART+'cup-%s.webp'%n).resize((384,384),Image.LANCZOS)),(k*384,0))
save(cups,'cups',90)
d=Image.new('RGBA',(384*5,384))
for k in range(5): d.paste(clean(L(O+'q_duel%d.png'%k).resize((384,384),Image.LANCZOS)),(k*384,0))
save(d,'duels',90); save(clean(L(O+'q_dummy.png')),'dummy')
b=Image.new('RGBA',(233*5,233))
for k in range(5): b.paste(clean(L(O+'q_ball%d.png'%k)),(k*233,0))
save(b,'balls'); w=Image.new('RGBA',(253*5,253*2))
for k in range(10): w.paste(clean(L(O+'q_wheel%d.png'%k)),(k%5*253,k//5*253))
save(w,'wheel')
# цепь: ровно один повтор, две звена по .4032 единицы под углом 26 градусов; сшита сама с собой
ch=np.asarray(L(O+'q_chain.png')).astype(float); per=2*.36*1.12*math.cos(math.radians(26))*133; H=ch.shape[0]; N=96
def strip(y0): ys=y0+np.arange(N)*per/N; return np.stack([map_coordinates(ch[...,k],np.meshgrid(ys,np.arange(ch.shape[1]),indexing='ij'),order=1) for k in range(4)],-1)
best=min(range(0,40),key=lambda s:np.abs(strip(H/2-per+s)-strip(H/2+s)).mean()); one=strip(H/2-per/2+best); print('шов',round(float(np.abs(one[0]-strip(H/2-per/2+best+per)[0]).mean()),2),'повтор',round(per,2),'ширина',one.shape[1])
im=clean(Image.fromarray(np.clip(np.concatenate([one]*3),0,255).astype(np.uint8))).crop((0,N,one.shape[1],2*N)); save(im,'chain',94)
# красный круг: рваный край и зерно, как оттиск
random.seed(5); np.random.seed(5); n=820; yy,xx=np.mgrid[0:n,0:n]; r=np.hypot(xx-n/2,yy-n/2); an=np.arctan2(yy-n/2,xx-n/2)
nz=G(np.random.rand(n,n),1.2); nz=(nz-nz.mean())/nz.std(); big=G(np.random.rand(n,n),14); big=(big-big.mean())/big.std()
edge=n/2-16+big*2.2+nz*1.5; al=np.clip((edge-r)/1.6,0,1); grain=np.clip((nz-2.25)*3,0,1)*(1-np.clip((r-n*.18)/(n*.3),0,1)*.0); al=al*(1-grain*.85)
tone=1+big*.018+nz*.012-np.clip((yy/n-.55),0,1)*.42; o=np.zeros((n,n,4)); o[...,:3]=np.array([203,37,18])*tone[...,None]; o[...,3]=al*255; save(clean(Image.fromarray(np.clip(o,0,255).astype(np.uint8))),'disc',90)
# задник: почти чёрный, видно только снизу от металла
if os.path.exists(O+'r_back.png'):
    a=np.asarray(L(O+'r_back.png').convert('RGB').resize((1720,720),Image.LANCZOS)).astype(float)/255; a=np.stack([G(a[...,k],1.3) for k in range(3)],-1); y=np.linspace(0,1,720)[:,None,None]; x=np.linspace(-1,1,1720)[None,:,None]
    g=a.mean(2,keepdims=True); a=g+(a-g)*.72; k=.10+.10*y+.34*np.clip(y-.62,0,1)**1.3*2.2; k=k*(1-.45*np.exp(-((x-.05)/.42)**2)*np.exp(-((y-.40)/.34)**2)); a=a*k
    a+=np.array([.052,.044,.042])*(1-y*.4)*.75; Image.fromarray((np.clip(a,0,1)*255+np.random.rand(720,1720,1)*1.2).clip(0,255).astype(np.uint8)).save(A+'back.webp',quality=93,method=6); open(A+'back.webp.import','w').write(KEEP); print('back',os.path.getsize(A+'back.webp')//1024,'КБ')
