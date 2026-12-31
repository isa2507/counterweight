# tpack.py выход.webp выход.bin : все части в один лист, подрезаны; таблица: x y w h (в листе), ox oy (левый верх от подошв) - по шесть чисел int16
import json, os, sys, math, struct, numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt as E
P_=os.environ.get('OB_P','/tmp/claude-0/s/708568244548/scratchpad/ob/p/'); N=4096; GAP=2
# порядок частей - договор с weight/tall.gd
LEGS=['idle','brace','dash']+['run%d'%k for k in range(8)]; ARMS='idle fwd back wind throw guard open'.split()
PARTS=['legs_'+n for n in LEGS]+['armL_'+n for n in ARMS]+['armR_'+n for n in ARMS]+['body%d_0'%k for k in range(4)]+['pad%dL_0'%k for k in range(5)]+['pad%dR_0'%k for k in range(5)]+['pad%dR_1'%k for k in range(5)]+['helm%d_0'%k for k in range(9)]+['cape_%d'%k for k in range(3)]+['flap_0']+['plate_%d'%k for k in range(3)]
names=['%s_%02d'%(p,d) for p in PARTS for d in range(16)]; J=[]
# тень на полу: тело из овалов, вытянутое от солнца; дальний край рвётся на штрихи. Кладётся вдвое мельче
def shade(d,K=32):
    from scipy.ndimage import gaussian_filter as G
    t=d*math.tau/16; ux,uy=math.cos(t),math.sin(t); sx,sy=.46,-.077; M=5; w,h=round(5.0*K),round(3.9*K); cx,cy=round(1.75*K),round(2.0*K); yy,xx=np.mgrid[0:h,0:w].astype(np.float32); X=(xx-cx)/K; Y=(yy-cy)/K; m=np.zeros((h,w),bool); far=np.full((h,w),1.,np.float32)
    for z in np.linspace(0,5.5,64):
        if z<1.45: R=[(.56,.40,.44),(-.56,.40,.44)]
        elif z<2.0: R=[(0,.80,.58)]
        elif z<2.8: R=[(0,1.12,.72)]
        elif z<3.8: R=[(0,1.58,.80)]
        else: R=[(0,.90,.92)]
        for off,a,b in R:
            qx=X-z*sx-off*-uy; qy=Y-z*sy-off*ux; f=(qx*ux+qy*uy)/b; r=(-qx*uy+qy*ux)/a; s_=f*f+r*r<1; m|=s_; far=np.where(s_,np.minimum(far,z/5.5),far)
    ph=(xx*.34+yy*.94)/4.4; n=G(np.random.RandomState(3).rand(h,w),4); n=(n-n.mean())/n.std(); tri=np.abs(((ph+n*.2)%1)-.5)*2; k=np.clip((far-.36)/.62,0,1); on=m&(tri>k*1.02-.02)
    q=np.zeros((h,w,4),np.uint8); q[...,:3]=(22,20,21); q[...,3]=(G(on.astype(np.float32),.5)*255).clip(0,255); return q,-cx*2,-cy*2
SH=[shade(d) for d in range(16)]
for n in names: J.append(json.load(open(P_+n+'.json')) if os.path.exists(P_+n+'.json') else None)
for d in range(16): J.append(dict(w=SH[d][0].shape[1],h=SH[d][0].shape[0],x=SH[d][1],y=SH[d][2])); names.append('shade_%02d'%d)
print('частей',len(names),'нет',[n for n,j in zip(names,J) if j is None][:6],'площадь %.1f Мпк'%(sum((j['w']+GAP)*(j['h']+GAP) for j in J if j)/1e6))
order=sorted([i for i,j in enumerate(J) if j],key=lambda i:(-J[i]['h'],-J[i]['w'])); sky=[(0,0,N)]; at={}                    # небоскрёб: (x, y, ширина)
def fit(w,h):
    best=None
    for k in range(len(sky)):
        x=sky[k][0]
        if x+w>N: break
        y=0; r=w; m=k
        while r>0: y=max(y,sky[m][1]); r-=sky[m][2]-(max(0,x-sky[m][0])); m+=1
        if y+h<=N and (best is None or (y+h,x)<best[:2]): best=(y+h,x,y)
    return best
for i in order:
    w,h=J[i]['w']+GAP,J[i]['h']+GAP; b=fit(w,h)
    if b is None: sys.exit('не влезло: '+names[i])
    _,x,y=b; at[i]=(x,y); new=[]
    for a,c,s in sky:
        if a+s<=x or a>=x+w: new.append((a,c,s)); continue
        if a<x: new.append((a,c,x-a))
        if a+s>x+w: new.append((x+w,c,a+s-x-w))
    new.append((x,y+h,w)); new.sort(); sky=[]
    for q in new:
        if sky and sky[-1][1]==q[1] and sky[-1][0]+sky[-1][2]==q[0]: sky[-1]=(sky[-1][0],q[1],sky[-1][2]+q[2])
        else: sky.append(q)
H=max(y+J[i]['h']+GAP for i,(x,y) in at.items()); H=(H+63)//64*64; im=np.zeros((H,N,4),np.uint8); tab=[]
for i,n in enumerate(names):
    if J[i] is None: tab+=[0]*6; continue
    x,y=at[i]; j=J[i]; a=SH[int(n[-2:])][0] if n.startswith('shade') else np.asarray(Image.open(P_+n+'.png')); im[y+1:y+1+j['h'],x+1:x+1+j['w']]=a; tab+=[x+1,y+1,j['w'],j['h'],j['x'],j['y']]
o=im[...,3]==0; q=E(o,return_distances=False,return_indices=True); rgb=im[...,:3][q[0],q[1]]; im[...,:3]=np.where(o[...,None],rgb,im[...,:3])
Image.fromarray(im).save(sys.argv[1],quality=int(os.environ.get('Q','90')),alpha_quality=95,exact=True,method=4); open(sys.argv[2],'wb').write(struct.pack('<%dh'%len(tab),*tab))
print('лист',N,'x',H,'байт',os.path.getsize(sys.argv[1]),'таблица',len(tab)*2)
