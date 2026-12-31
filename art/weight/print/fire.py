# Огонь для «Огненного шара»: четыре языка, вспышка и подпалина на полу. Плоские краски афиши и гравюрный штрих по ходу пламени.   fire.py
import os, math, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E
OUT=os.path.dirname(os.path.abspath(__file__))+'/../../../assets/weight/rich/fire.webp'; K=4
INK,RED,ORA,HOT=[np.array(c,np.float32) for c in((24,20,21),(206,48,24),(240,122,40),(239,230,216))]      # краски афиши: чернила, красный, рыжий, бумага
def noise(n,s,seed): a=G(np.random.RandomState(seed).rand(n,n).astype(np.float32),s,mode='wrap'); return (a-a.mean())/a.std()
def paint(v,flow,n,seed):                                # v - жар 0..1 (меньше нуля - пусто), flow - координата поперёк струи
    v=v+noise(n,7*K/4,seed)*.018; body=v>0; rgb=np.zeros((n,n,3),np.float32); rgb[:]=RED
    for t,c in((.24,ORA),(.62,HOT)): rgb[v>t]=c
    ph=np.abs((flow*7+noise(n,30,seed+1)*.10)%1-.5)*2      # штрих вдоль языка: густой у края, к сердцевине пропадает
    rgb[body&(ph<np.clip((.62-v)*.95,0,.50))]=INK
    e=E(body); rgb[body&(e<K*(2.3+.8*noise(n,26,seed+2)))]=INK
    return np.dstack([rgb,body*255.])
def small(q,n):
    p=q.copy(); p[...,:3]*=p[...,3:]/255; o=np.stack([np.asarray(Image.fromarray(p[...,k].astype(np.float32)).resize((n,n),Image.BOX)) for k in range(4)],-1)
    o[...,:3]/=np.maximum(o[...,3:]/255,.004); return Image.fromarray(o.clip(0,255).astype('u1'))
def tongue(seed,bend,curl,forks):                         # растёт слева направо, корень в (0.10, 0.5)
    n=256*K; y,x=np.mgrid[0:n,0:n].astype(np.float32)/n; best=np.full((n,n),-1,np.float32); fl=np.zeros((n,n),np.float32)
    for x0,L,W,y0,b,c in [(.06,.88,.155,.5,bend,curl)]+forks:
        t=(x-x0)/L; cy=y0+b*np.sin(np.clip(t,0,1)*math.pi*1.7)*.55+c*np.clip(t,0,1)**2.2; tt=np.clip(t,0,1)
        w=W*np.sqrt(np.clip(tt/.16,0,1)*(2-np.clip(tt/.16,0,1)))*(1-tt)**.62; s=(y-cy)/np.maximum(w,1e-4)
        v=np.where((t>0)&(t<1)&(np.abs(s)<1),(1-np.abs(s)**1.5)*(.90-.72*tt),-1); m=v>best; best=np.where(m,v,best); fl=np.where(m,s*.55+tt*.25,fl)
    return small(paint(best,fl,n,seed),256)
T=[tongue(1,.22,-.20,[(.10,.50,.085,.66,.08,.14)]),tongue(2,-.24,.20,[(.16,.44,.075,.33,-.06,-.12),(.08,.34,.06,.69,.02,.08)]),
   tongue(3,.18,.16,[(.14,.56,.08,.36,-.10,-.06)]),tongue(4,-.20,-.15,[(.12,.40,.08,.68,.08,.10),(.20,.36,.05,.34,-.05,-.08)])]
def burst(seed):                                         # вспышка: рваная звезда языков
    n=512*K; y,x=(np.mgrid[0:n,0:n].astype(np.float32)/n-.5)*2; r=np.hypot(x,y); a=np.arctan2(y,x); R=np.random.RandomState(seed); edge=np.zeros_like(r)
    for i in range(13):
        g=math.tau*(i+R.uniform(-.3,.3))/13; L=R.uniform(.62,.97); d=np.abs((a-g-(r-.3)*R.uniform(-.5,.5)+math.pi)%math.tau-math.pi); edge=np.maximum(edge,.40+(L-.40)*np.clip(1-d/R.uniform(.17,.27),0,1)**1.35)
    return small(paint(np.where(r<edge,1-(r/np.maximum(edge,.01))**1.25,-1),a*2.6/ math.pi*2,n,seed),512)
def scorch(seed):                                        # подпалина: сажа штрихом от середины, краёв нет
    n=512*K; y,x=(np.mgrid[0:n,0:n].astype(np.float32)/n-.5)*2; r=np.hypot(x,y)+noise(n,40,seed)*.05; a=np.arctan2(y,x); ph=np.abs((a*58/math.tau+noise(n,24,seed+1)*.16)%1-.5)*2
    k=np.clip(1.15-r*1.25,0,1); on=(ph<k)|(r<.20); return small(np.dstack([np.tile(INK,(n,n,1)),np.where(on&(r<.95),210.,0)]),512)
o=Image.new('RGBA',(1024,768))
for i,t in enumerate(T): o.paste(t,(i*256,0))
o.paste(burst(5),(0,256)); o.paste(scorch(9),(512,256)); o.save(OUT,method=6,exact=True,quality=92); open(OUT+'.import','w').write('[remap]\n\nimporter="keep"\n')
