# Крашеная сталь из портрета: берём ровные места лат, убираем общий свет и сшиваем бесшовную ткань тем же мазком.
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G
HERE=os.path.dirname(os.path.abspath(__file__))+'/'
rs=np.random.RandomState(4)
im=np.asarray(Image.open(HERE+'../gpt/geroy.webp').convert('RGBA')).astype(np.float32)/255
L=im[...,:3]@np.array([.3,.59,.11],np.float32)
flat=im[...,:3]/(G(L,46)[...,None]+.02)*.5
rects=[(375,190,480,320),(545,190,665,320),(440,560,600,640),(80,655,205,745),(70,772,330,850),(75,868,290,945),(820,655,945,745),(690,772,940,850),(735,868,945,945)]
B,O=72,26; N=1024
def pick():
    x0,y0,x1,y1=rects[rs.randint(len(rects))]
    x=rs.randint(x0,max(x0+1,x1-B)); y=rs.randint(y0,max(y0+1,y1-B)); p=flat[y:y+B,x:x+B]
    if rs.rand()<.5: p=p[:,::-1]
    return p
def cut(e):
    c=e.copy()
    for i in range(1,len(c)):
        a=np.pad(c[i-1],1,constant_values=1e9); c[i]+=np.minimum(np.minimum(a[:-2],a[1:-1]),a[2:])
    j=int(c[-1].argmin()); m=np.zeros_like(e)
    for i in range(len(c)-1,-1,-1):
        m[i,j:]=1
        if i: lo=max(0,j-1); j=lo+int(c[i-1,lo:j+2].argmin())
    return m
st=B-O; n=N//st+1; W=n*st; out=np.zeros((W+B,W+B,3),np.float32)
for r in range(n+1):
    for q in range(n+1):
        y,x=r*st,q*st
        if y+B>W+B or x+B>W+B: continue
        old=out[y:y+B,x:x+B].copy(); best=None
        for _ in range(60):
            p=pick()
            if p.shape!=(B,B,3): continue
            e=0
            if q: e+=((p[:,:O]-old[:,:O])**2).sum()
            if r: e+=((p[:O]-old[:O])**2).sum()
            if best is None or e<best[0]: best=(e,p)
        p=best[1]; m=np.ones((B,B),np.float32)
        if q: m[:,:O]*=cut(((p[:,:O]-old[:,:O])**2).sum(2))
        if r: m[:O]*=cut(((p[:O]-old[:O])**2).sum(2).T).T
        m=G(m,1.2)[...,None] if (q or r) else m[...,None]
        out[y:y+B,x:x+B]=old*(1-m)+p*m
t=out[:N,:N]; f=96                       # края сходятся
w=np.linspace(0,1,f)[None,:,None]; t2=t.copy(); t2[:,:f]=out[:N,N:N+f][:, :f]*(1-w)+t[:,:f]*w if out.shape[1]>=N+f else t[:,:f]
t=t2; w=np.linspace(0,1,f)[:,None,None]; t3=t.copy()
if out.shape[0]>=N+f: t3[:f]=out[N:N+f,:N]*(1-w)+t[:f]*w
t=t3; t=t/G(t.mean(2),60,mode='wrap')[...,None]*.5
Image.fromarray((np.clip(t,0,1)*255).astype(np.uint8)).save(HERE+'src/steel.webp',quality=94,method=6)
print(t.mean(),t.std())
