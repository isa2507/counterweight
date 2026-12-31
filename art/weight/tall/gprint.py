# gprint.py выход.webp выход.bin [лист.jpg] : печать и лист стоячего великана. Снимает colos.py в ob/g. Порядок частей - договор с weight/tall.gd (Tall.Big)
import sys, os, json, struct, math, numpy as np
from multiprocessing import Pool
from PIL import Image
from scipy.ndimage import distance_transform_edt as E, gaussian_filter as G
sys_argv=sys.argv; import tprint
tprint.T='/tmp/claude-0/s/708568244548/scratchpad/ob/g/'; tprint.U=50; U=50; N=2048 if len(sys_argv)>9 else 4096; GAP=2
PARTS=['glegs_stand','glegs_stepL','glegs_stepR','glegs_stomp','gbody_0','gbody_1','ghead_0','gfist_0']
names=['%s_%02d'%(p,d) for p in PARTS for d in range(16)]
def one(f):
    kind,_,d=f.split('_'); r=tprint.part(f,under=['gbody_0_'+d] if kind=='ghead' else [],per=6.4,line=1.15,ring=2.0,depth=560); return r and (r[0],int(r[2]),int(r[3]))
def shade(d,K=16):                                   # тень от солнца: ноги, туловище, плечи, шлем; дальний край рвётся на штрихи
    t=d*math.tau/16; ux,uy=math.cos(t),math.sin(t); sx,sy=.40,-.067; w,h=round(12.5*K),round(8.4*K); cx,cy=round(4.0*K),round(4.6*K); yy,xx=np.mgrid[0:h,0:w].astype(np.float32); X=(xx-cx)/K; Y=(yy-cy)/K; m=np.zeros((h,w),bool); far=np.ones((h,w),np.float32)
    for z in np.linspace(0,9.6,80):
        R=[(1.2,.75,.95),(-1.2,.75,.95)] if z<3.6 else [(0,2.0,1.6)] if z<6.3 else [(0,3.5,1.15)] if z<8.2 else [(0,1.2,1.2)]
        for off,a,b in R:
            qx=X-z*sx+off*uy; qy=Y-z*sy-off*ux; f=(qx*ux+qy*uy)/b; r=(-qx*uy+qy*ux)/a; s_=f*f+r*r<1; m|=s_; far=np.where(s_,np.minimum(far,z/9.6),far)
    ph=(xx*.34+yy*.94)/4.4; n=G(np.random.RandomState(3).rand(h,w),4); n=(n-n.mean())/n.std(); tri=np.abs(((ph+n*.2)%1)-.5)*2; k=np.clip((far-.36)/.62,0,1); on=m&(tri>k*1.02-.02)
    q=np.zeros((h,w,4),np.float32); q[...,:3]=np.array((22,20,21))/255; q[...,3]=G(on.astype(np.float32),.5).clip(0,1); return q,round(-cx*U/K),round(-cy*U/K)
if __name__=='__main__':
    with Pool(4) as p: S_=p.map(one,names,2)
    S_+=[shade(d) for d in range(16)]; print('пусто',[n for n,s in zip(names,S_) if s is None],'площадь %.1f'%(sum((s[0].shape[0]+GAP)*(s[0].shape[1]+GAP) for s in S_)/1e6))
    at=[None]*len(S_); sky=[(0,0,N)]
    for i in sorted(range(len(S_)),key=lambda i:(-S_[i][0].shape[0],-S_[i][0].shape[1])):
        h,w=S_[i][0].shape[0]+GAP,S_[i][0].shape[1]+GAP; best=None
        for k in range(len(sky)):
            x=sky[k][0]
            if x+w>N: break
            y=0; r=w; m=k
            while r>0: y=max(y,sky[m][1]); r-=sky[m][2]; m+=1
            if best is None or (y+h,x)<best[:2]: best=(y+h,x,y)
        _,x,y=best; at[i]=(x+1,y+1); new=[]
        for a,c,s in sky:
            if a+s<=x or a>=x+w: new.append((a,c,s)); continue
            if a<x: new.append((a,c,x-a))
            if a+s>x+w: new.append((x+w,c,a+s-x-w))
        new.append((x,y+h,w)); new.sort(); sky=[]
        for q in new:
            if sky and sky[-1][1]==q[1] and sky[-1][0]+sky[-1][2]==q[0]: sky[-1]=(sky[-1][0],q[1],sky[-1][2]+q[2])
            else: sky.append(q)
    H=(max(y+s[0].shape[0]+GAP for s,(x,y) in zip(S_,at))+63)//64*64; im=np.zeros((H,N,4),np.float32); tab=[]
    for (q,ox,oy),(x,y) in zip(S_,at): h,w=q.shape[:2]; im[y:y+h,x:x+w]=q; tab+=[x,y,w,h,ox,oy]
    o=im[...,3]<=0; q=E(o,return_distances=False,return_indices=True); im[...,:3]=np.where(o[...,None],im[...,:3][q[0],q[1]],im[...,:3])
    Image.fromarray((im.clip(0,1)*255+.5).astype('u1')).save(sys_argv[1],quality=80,alpha_quality=95,exact=True,method=4); open(sys_argv[2],'wb').write(struct.pack('<%dh'%len(tab),*tab)); print('лист',N,H,os.path.getsize(sys_argv[1]),'чисел',len(tab))
    if len(sys_argv)>3:                               # собранный великан с восьми сторон, с кулаками на местах
        c=520; w=Image.new('RGBA',(c*4,c*2),(94,60,52,255)); F=.5/math.sin(math.radians(60))*U
        for j in range(8):
            d=j*2; a=d*math.tau/16; bx,by=j%4*c+250,j//4*c+440
            def put(n,dx=0,dy=0,k=1.0):
                q,ox,oy=S_[n]; q=q.copy(); q[...,3]*=k; t=Image.fromarray((q.clip(0,1)*255).astype('u1'))
                if n>=128: t=t.resize((round(t.size[0]*U/16),round(t.size[1]*U/16)))
                l=Image.new('RGBA',w.size); l.paste(t,(round(bx+dx+ox),round(by+dy+oy))); w.alpha_composite(l)
            put(128+d,k=.55); put((1 if j%2 else 0)*16+d); fs=[]
            for sd,fw,up in((2.9,1.2,4.2),(-2.9,1.2,4.2)): fs.append(((math.cos(a)*fw-math.sin(a)*sd)*U,(math.sin(a)*fw+math.cos(a)*sd)*U-up*F))
            back=math.sin(a)<-.1
            if back: [put(112+d,*f) for f in fs]
            put(64+d); put(96+d)
            if not back: [put(112+d,*f) for f in fs]
        w.convert('RGB').save(sys_argv[3],quality=92)
