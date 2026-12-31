# Облако пара для завесы: клубы как гравюра. Высота - из мягко слитых искажённых шаров, штрих идёт по высоте, толще в тени.   smoke.py
import os, math, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, map_coordinates as M, distance_transform_edt as E
OUT=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/rich/smoke.webp'; Z=1536
rng=np.random.RandomState(11); yy,xx=np.mgrid[0:Z,0:Z].astype(np.float32); X=(xx/Z-.5)*2; Y=(yy/Z-.5)*2
def noise(s,seed): n=G(np.random.RandomState(seed).rand(Z,Z).astype(np.float32),s,mode='wrap'); return (n-n.mean())/n.std()
X=X+noise(90,1)*.013+noise(30,3)*.0035; Y=Y+noise(90,2)*.013+noise(30,4)*.0035      # края рваные, а не циркулем
P=[]
for R,n,r0,r1,z in((.70,17,.13,.25,.00),(.47,12,.16,.26,.10),(.25,7,.16,.25,.17),(.06,2,.17,.22,.24)):
    for i in range(n): g=math.tau*(i+rng.uniform(-.28,.28))/n+R*3; q=R*rng.uniform(.84,1.12); P.append((math.cos(g)*q,math.sin(g)*q,rng.uniform(r0,r1),z+rng.uniform(-.05,.05)))
H=np.full((Z,Z),-9,np.float32); W=np.full((Z,Z),-1,np.int32)
for k,(x,y,r,z) in enumerate(P):
    d=r*r-(X-x)**2-(Y-y)**2; h=np.where(d>0,np.sqrt(np.maximum(d,0))+z,-9); m=h>H; H=np.where(m,h,H); W=np.where(m,k,W)
body=H>-8; H0=np.where(body,H,0); S=G(H0,9); gy,gx=np.gradient(S); L=1/np.sqrt(1+(gx*Z/2)**2+(gy*Z/2)**2); lam=((-gx*Z/2)*-.52+(-gy*Z/2)*-.60+.80)*L
occ=G(H0,34)-S; sh=np.clip(.14+.80*lam-occ*1.3,0,1)                                # тень: сторона от света и щели между клубами
ph=(S*46+noise(40,7)*.18); tri=np.abs(ph%1-.5)*2                                    # линии по высоте: обнимают клуб
dark=np.clip((.56-sh)/.62,0,.80); ink=(tri<dark*1.10-.10)&body
A=np.array([(134,142,146),(170,177,178),(206,210,205)],np.float32); t=np.digitize(sh+noise(9,8)*.012,[.34,.70]); rgb=A[t]
crease=np.zeros((Z,Z),bool)
for a in(0,1): crease|=(W!=np.roll(W,1,a))
wid=np.clip((.62-G(sh,8))*11,0,4); line=(E(~crease)<wid)&body                          # граница клуба видна только в тени
edge=body&(E(body)<6+2*noise(30,9)); rgb[ink|line|edge]=(24,22,24)
al=body.astype(np.float32)*255; q=np.dstack([rgb,al]).astype('u1'); im=Image.fromarray(q); pm=np.asarray(im).astype(np.float32); pm[...,:3]*=pm[...,3:]/255
o=np.stack([np.asarray(Image.fromarray(pm[...,k]).resize((768,768),Image.BOX)) for k in range(4)],-1); o[...,:3]/=np.maximum(o[...,3:]/255,.004); Image.fromarray(o.clip(0,255).astype('u1')).save(OUT,method=6,exact=True,quality=92)
open(OUT+'.import','w').write('[remap]\n\nimporter="keep"\n')
