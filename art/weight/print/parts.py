# Детали бойца для афиши: parts.py папка_снимков. Пишет assets/weight/poster и weight/parts.gd с местами деталей.
import sys, os, numpy as np
from PIL import Image
from multiprocessing import Pool
from engrave import engrave
from cloth import pattern, NAMES
HERE=os.path.dirname(os.path.abspath(__file__))+'/'; ROOT=HERE+'../../../'; OUT=ROOT+'assets/weight/poster/'; SRC=sys.argv[1].rstrip('/')+'/'; H=1430
def job(q):
    n,k=q; p=None
    if n=='cloth':
        i=np.asarray(Image.open(SRC+'cloth_i.png')); ys,xs=np.where(i[...,3]>128); W_,H_=i.shape[1],i.shape[0]; x0,x1,y0,y1=xs.min()/W_,xs.max()/W_,ys.min()/H_,ys.max()/H_
        if k: p=lambda u,v:pattern(k,((u-x0)/(x1-x0)-.5)/(.80+.20*(v-y0)/(y1-y0))+.5,(v-y0)/(y1-y0),(y1-y0)*H_/((x1-x0)*W_))
    a,X,Y=engrave(SRC+n,H,2,holes=n.startswith('suit'),pattern=p); m=a[...,3]>.01; ys,xs=np.where(m); y0,y1,x0,x1=max(0,ys.min()-3),min(a.shape[0],ys.max()+4),max(0,xs.min()-3),min(a.shape[1],xs.max()+4)
    return n,k,(int(x0+X),int(y0+Y),int(x1-x0),int(y1-y0)),(a[y0:y1,x0:x1]*255+.5).astype('u1')
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True); jobs=[('suit%d'%i,0) for i in range(5)]+[('cloth',i) for i in range(8)]+[('helm%d'%i,0) for i in range(9)]+[('ball%d'%i,0) for i in range(5)]+[('chest%d'%i,0) for i in range(2)]
    with Pool(4) as p: R=p.map(job,jobs,1)
    put=lambda im,n:(im.save(OUT+n+'.webp',quality=92,method=6,exact=True),open(OUT+n+'.webp.import','w').write('[remap]\n\nimporter="keep"\n')); T={}
    for n,k,r,a in R:
        if n.startswith('suit'): put(Image.fromarray(a),n); T.setdefault('SUIT',[]).append((r,(0,0)))
    for key,cols in(('cloth',8),('helm',5),('ball',5),('chest',2)):          # остальное листами
        g=[(r,a) for n,k,r,a in R if n.startswith(key)]; cw,ch=max(r[2] for r,a in g)+4,max(r[3] for r,a in g)+4; rows=-(-len(g)//cols); s=Image.new('RGBA',(cw*cols,ch*rows),(0,0,0,0))
        for i,(r,a) in enumerate(g): x,y=i%cols*cw+2,i//cols*ch+2; s.paste(Image.fromarray(a),(x,y)); T.setdefault(key.upper(),[]).append((r,(x,y)))
        put(s,key+'s')
    f=open(ROOT+'weight/parts.gd','w'); f.write('class_name WeightParts\nextends RefCounted\n## Где стоит каждая деталь бойца на афише. Пишет art/weight/print/parts.py, руками не править.\n## [место в кадре бойца, место на листе]; кадр бойца %d точек в высоту и %d в ширину.\n\nconst FRAME := Vector2(%d, %d)\n'%(H,round(H*988/1425),round(H*988/1425),H))
    for k,v in T.items(): f.write('const %s := [\n'%k+''.join('\t[Rect2(%d, %d, %d, %d), Vector2(%d, %d)],\n'%(*r,*o) for r,o in v)+']\n')
