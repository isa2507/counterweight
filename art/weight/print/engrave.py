# Гравюра для афиши: из снимков hero.py - оттиск. Возвращает RGBA в кадре 988x1425 долей, высотой h точек.
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E, zoom
INK=np.array([22,20,21.]); BONE=np.array([236,226,203.]); RED=np.array([206,38,24.]); EYE=np.array([255,196,70.]); HIDE=np.array([196,150,108.]); COP=np.array([214,140,92.])
def engrave(p,h=1430,Q=2,holes=False,pattern=None,seed=4):
    P=lambda n:np.asarray(Image.open(p+'_%s.png'%n)); c=P('c').astype(np.float32); d=P('d').astype(np.float32); i=P('i').astype(np.int32)
    n=65535. if c.max()>255 else 255.; a=c[...,3]/n; L=c[...,:3].mean(-1)/n; dep=d[...,0]/(65535. if d.max()>255 else 255.)
    key=i[...,0]*256+i[...,1]; key[i[...,3]<128]=-1; role=np.round(i[...,2]/30).astype(int); role[i[...,3]<128]=-1
    ys,xs=np.where(a>.5); y0,x0=max(0,ys.min()-24),max(0,xs.min()-24); cr=(slice(y0,ys.max()+25),slice(x0,xs.max()+25)); HF,WF=a.shape; a,L,dep,key,role=[v[cr] for v in(a,L,dep,key,role)]      # только место вещи
    k=h*Q/HF; oy,ox=round(y0*k/Q)*Q,round(x0*k/Q)*Q; near=E(a<.5,return_distances=False,return_indices=True); L=L[near[0],near[1]]; dep=dep[near[0],near[1]]
    up=lambda m,o=1:zoom(m,k,order=o); A=up(a); L=up(L); dep=up(dep); key=up(key,0); role=up(role,0); HH,WW=A.shape; U=h*Q/2144.      # U: все толщины считаны для листа 2144
    L=L/np.percentile(L[A>.5],97); L=G(L,1.0)+(G(L,1.0)-G(L,9*U))*.9
    yy,xx=np.mgrid[0:HH,0:WW].astype(np.float32); yy+=oy; xx+=ox; rng=np.random.RandomState(seed); wob=G(rng.rand(HH,WW),14*U); wob=(wob-wob.mean())/wob.std()
    per=12.15*U; ph=(yy+G(dep,2)*600*U+wob*1.6*U)/per; tri=np.abs((ph%1)-.5)*2                                   # линии огибают форму
    T_=np.where(role==2,L*1.45,np.where(role==1,L*1.25,np.where(role==6,L*.62,np.where(role==7,L*.3,L*.86)))); dark=np.clip((.90-T_)/.50,0,1); ink=(tri<dark*1.16-.08)|(T_<.42); ink&=~(T_>.86)
    ed=np.zeros((HH,WW),bool)
    for ax in(0,1): ed|=key!=np.roll(key,1,ax)
    dd=np.abs(np.gradient(dep)[0])+np.abs(np.gradient(dep)[1]); ed|=dd>.030/U; ln=E(~ed)<3.4*U*(1+.35*wob).clip(.5,1.6); body=A>.5; out=((~body)&(E(~body)<4.8*U))|(body&(E(body)<3.2*U))
    k1=((ink|ln)&body)|out; eye=(role==3)&body; k1&=~eye
    col=np.empty((HH,WW,3),np.float32); col[:]=BONE
    for r,q in((1,RED),(3,EYE),(4,HIDE),(5,COP)): col[role==r]=q
    if pattern is not None: m=pattern(xx/(WF*k),yy/(HF*k))&(role==1); col[m]=BONE
    al=(body|out); far=E(~al)<3*Q*U
    if holes: hole=(role==1)&body&~ln; al&=~hole                      # сюда накидка подкладывается снизу
    grain=G(rng.rand(HH,WW),1.1*Q*U); grain=(grain-grain.mean())/grain.std(); s=lambda m:np.clip((G(m.astype(np.float32),1.0*Q/2)+grain*.10-.5)*4+.5,0,1)
    blot=G(rng.rand(HH//4,WW//4),9*U); blot=zoom((blot-blot.mean())/blot.std(),(HH/(HH//4),WW/(WW//4)),order=1)[:HH,:WW]
    m=s(k1)*(1-np.clip((grain*.75+blot*.62-2.35)*3,0,1)*.8); q=np.dstack([(col*(1-m[...,None])+INK*m[...,None])/255,s(al)*far]); q[...,:3]*=q[...,3:]
    q=q[:HH//Q*Q,:WW//Q*Q]; q=np.stack([np.asarray(Image.fromarray(q[...,z].astype(np.float32)).resize((WW//Q,HH//Q),Image.BOX)) for z in range(4)],-1).clip(0,1); q[...,:3]=np.where(q[...,3:]>.004,q[...,:3]/np.maximum(q[...,3:],.004),0); return q.clip(0,1),ox//Q,oy//Q
if __name__=='__main__':                              # лист для глаз: engrave.py папка выход.png имена...
    import sys; W=[]
    for n in sys.argv[3:]:
        q=engrave(sys.argv[1]+'/'+n,1430,1)[0]; a=q[...,3]>.02; ys,xs=np.where(a); q=q[max(0,ys.min()-10):ys.max()+10,max(0,xs.min()-10):xs.max()+10]; W.append(Image.fromarray((q*255).astype('u1')))
    H=max(w.height for w in W); s=Image.new('RGB',(sum(w.width+20 for w in W),H),(108,164,184)); x=0
    for w in W: s.paste(w,(x+10,H-w.height),w); x+=w.width+20
    s.save(sys.argv[2])
