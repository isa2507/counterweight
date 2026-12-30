# Из рендера в рисунок: мазок, контуры, стёртый свет. Делит на латы (их красит металл) и остальное.
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, uniform_filter as U, binary_dilation as D, distance_transform_edt as E
# paint.py рендер предметы выход масштаб [hero]; масштаб - во сколько раз крупнее 160 px на единицу
src,ids,out,Z=sys.argv[1],sys.argv[2],sys.argv[3],float(sys.argv[4]) if len(sys.argv)>4 else 1.0; HERO='hero' in sys.argv
b=np.asarray(Image.open(src).convert('RGBA')).astype(np.float32)/255; i=np.asarray(Image.open(ids).convert('RGBA')).astype(np.int32)
c,a=b[...,:3],b[...,3]; H,W=a.shape
near=E(a<.5,return_distances=False,return_indices=True); c=c[near[0],near[1]]
def kuwahara(c,r):
    L=c.mean(2); best=np.full((H,W),1e9,np.float32); o=c.copy(); s=2*r+1
    m=np.stack([U(c[...,k],r+1) for k in range(3)],2); v=U(L*L,r+1)-U(L,r+1)**2; h=(r+1)//2
    for dy in(-h,h):
        for dx in(-h,h):
            mm=np.roll(m,(dy,dx),(0,1)); vv=np.roll(v,(dy,dx),(0,1)); w=vv<best; best[w]=vv[w]; o[w]=mm[w]
    return o
r=max(1,round(1.6*Z)); k=kuwahara(c,r); c=c*.45+k*.55
c=np.clip(c+(c-G(c,(1.2*Z,1.2*Z,0)))*.45,0,1)                      # чётче кромка мазка
# контуры между предметами и по силуэту
key=i[...,0]*256+i[...,1]; key[i[...,3]<128]=-1
e=np.zeros((H,W),bool)
for d,ax in((1,0),(1,1)): q=key!=np.roll(key,d,ax); e|=q
inner=e&(i[...,3]>=128); d=E(~inner); line=np.clip(1.5*Z-d+.5,0,1); n=G(np.random.RandomState(1).rand(H,W),5*Z); n=(n-n.min())/(n.max()-n.min())
c=c*(1-(line*(.45+.45*n))[...,None])+np.array([.055,.042,.045])*(line*(.45+.45*n))[...,None]
# тон как у портрета: темнее низ, ярче свет
L=c@np.array([.3,.59,.11],np.float32); t=np.clip(L,0,1); t2=np.clip(t*1.12+.008,0,1); c=np.clip(c*(t2/(t+4e-3))[...,None],0,1)
if HERO:                                             # у пояса светло, под наплечниками тень, к сапогам темнее
    zz=(H-np.arange(H))/(160*Z)-.55; g=np.interp(zz,[0,1.0,2.6,3.6,4.05,4.35],[.66,.76,.98,1.0,.70,.42])[:,None,None]; warm=np.clip((c[...,0]-c[...,2])*3.2-.35,0,1)[...,None]; c=c*(g+(1-g)*warm*.7)
c=c*np.array([.99,1.01,.985])
free=(i[...,2]>128)&(i[...,3]>=128); fr=G(free.astype(np.float32),.6*Z)
edge=E(a>=.5); rim=np.clip(1.3*Z-edge+.5,0,1)[...,None]*.8; c=c*(1-rim)+np.array([.05,.038,.04])*rim
al=np.clip(G(a,.35*Z)*1.6-.3,0,1)
def save(m,name): Image.fromarray((np.dstack([c,al*m])*255).clip(0,255).astype(np.uint8)).save(out+name+'.png')
if HERO: save(1-fr,'_steel'); save(fr,'_kit')
else: save(np.ones_like(fr),'')
