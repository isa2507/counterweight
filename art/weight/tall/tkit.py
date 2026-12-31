# tkit.py палитра выход.webp выход.bin [лист.jpg] : стоячие вещи арены и их тени в один лист.
# Таблица: x y w h (место в листе) ox oy (левый верх от середины подошвы), числа int16; 1 клетка поля = PX точек. Порядок - договор с weight/tall.gd
import sys, os, math, struct, numpy as np
from pr import *
from scipy.ndimage import distance_transform_edt as E, gaussian_filter as G
PX=176; UN=PX/2                                       # единица модели = полклетки
SETS={'cop':dict(block='cop_block',block2='cop_oven',a='cop_a',a1='cop_a1',b='cop_b',tall='cop_tall',keg='cop_keg',coal='cop_coal',iron='cop_iron',boiler='ceh_boiler',trap='cop_trap',hot='cop_hot',wall='cop_wall0',side='cop_wall90',chest='cop_iron',corner='cop_block')}
#           высота в единицах, форма следа (k квадрат, o круг), половина следа
FOOT={'block':(1.0,'k',.90),'block2':(1.45,'k',.92),'a':(.78,'k',.92),'a1':(.74,'k',.92),'b':(.62,'k',.88),'tall':(1.50,'k',.92),'keg':(1.30,'o',.86),'coal':(1.10,'k',.90),'iron':(1.05,'k',.90),'boiler':(1.15,'o',.88),'chest':(1.05,'k',.90),'corner':(1.0,'k',.90)}
GROW=dict(block=1.5,block2=1.3,a=1.9,a1=1.9,b=1.45,tall=1.3,keg=1.3,coal=1.4,iron=1.55,boiler=1.4,chest=1.55,corner=1.5)      # во столько выше снято (stand.py kit, UPZ)
FOOT={k:(v[0]*GROW[k],*v[1:]) for k,v in FOOT.items()}
ORDER='block block2 a a1 b tall keg coal iron boiler trap hot wall side chest corner'.split()
SUN=(.60,-.10)                                        # куда и насколько тянется тень от единицы высоты (вправо и чуть вверх)
INK=(22,20,21)
def thing(n,pal):
    f=SETS[pal][n]; span=4.6 if n in('wall','side') else 3.4; out=round(span*UN*1.1547); kw=dict(per=7.4,line=1.25)
    cols=dict(d=(250,214,128),a=(206,140,62),l=(255,236,176)) if n=='chest' else None
    q=ink.print_('k/'+f,PAL[pal],out,cols=cols,**kw); a=q[...,3]>.02; cx=q.shape[1]/2; cy=q.shape[0]/2+.45*.577*UN
    if n=='wall': x0,x1=round(cx-1.7*UN),round(cx+1.7*UN); q=q[:,x0:x1]; cx-=x0
    if n=='side': y0,y1=round(cy-.45*UN-1.7*UN),round(cy-.45*UN+1.7*UN); q=q[y0:y1]; cy-=y0
    if n in('coal','block2'):                             # жаркий цвет на поле - это опасность: угли и топка тусклые
        f=(q[...,0]>q[...,1]*1.7)&(q[...,0]>.45); q[f,:3]*=np.array((.50,.62,.8) if n=='coal' else (.74,.72,.9),np.float32)
    a=q[...,3]>.02; ys,xs=np.where(a); x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
    if n in('wall','side'): x0,x1=(0,q.shape[1]) if n=='wall' else (x0,x1); y0,y1=(0,q.shape[0]) if n=='side' else (y0,y1)
    return q[y0:y1,x0:x1],round(x0-cx),round(y0-cy)
def hatch(mask,far,xx,yy,per=8.5):                   # сплошная у предмета, к концу рвётся на штрихи
    ph=(xx*.34+yy*.94)/per; w=G(np.random.RandomState(3).rand(*mask.shape),7); w=(w-w.mean())/w.std(); tri=np.abs(((ph+w*.22)%1)-.5)*2
    k=np.clip((far-.42)/.58,0,1); on=tri>k*1.02-.02; m=G((mask&on).astype(np.float32),.55); return m
def shade(n):
    h,form,r=FOOT[n]; vx,vy=h*SUN[0]*UN,h*SUN[1]*UN; M=8; w=round(2*r*UN+vx+2*M+6); hh=round(2*r*UN+abs(vy)+2*M+6); cx=r*UN+M; cy=r*UN+abs(vy)+M; yy,xx=np.mgrid[0:hh,0:w].astype(np.float32); m=np.zeros((hh,w),bool); far=np.full((hh,w),9.,np.float32)
    for t in np.linspace(0,1,28):
        dx,dy=xx-cx-vx*t,yy-cy-vy*t; s=(np.maximum(abs(dx),abs(dy))<r*UN) if form=='k' else (dx*dx+dy*dy<(r*UN)**2); m|=s; far=np.where(s,np.minimum(far,t),far)
    dist=np.clip((xx-cx-r*UN*.9)/max(vx,1),0,1); k=hatch(m,dist,xx,yy); q=np.zeros((hh,w,4),np.float32); q[...,:3]=np.array(INK)/255; q[...,3]=k; return q,round(-cx),round(-cy)
def pack(S_,N=1024,GAP=3):                           # полками: по высоте
    at=[None]*len(S_); x=y=hi=0
    for i in sorted(range(len(S_)),key=lambda i:-S_[i][0].shape[0]):
        h,w=S_[i][0].shape[:2]
        if x+w+GAP>N: x=0; y+=hi+GAP; hi=0
        at[i]=(x+1,y+1); x+=w+GAP; hi=max(hi,h)
    return at,y+hi+GAP
if __name__=='__main__':
    pal,out,tb=sys.argv[1:4]; S_=[thing(n,pal) for n in ORDER]+[shade(n) if n in FOOT else shade('a') for n in ORDER]
    N=1024; at,H=pack(S_,N); H=(H+63)//64*64; im=np.zeros((H,N,4),np.float32); tab=[]
    for (q,ox,oy),(x,y) in zip(S_,at): h,w=q.shape[:2]; im[y:y+h,x:x+w]=q; tab+=[x,y,w,h,ox,oy]
    o=im[...,3]<=0; q=E(o,return_distances=False,return_indices=True); im[...,:3]=np.where(o[...,None],im[...,:3][q[0],q[1]],im[...,:3])
    Image.fromarray((im.clip(0,1)*255+.5).astype('u1')).save(out,quality=92,alpha_quality=96,exact=True,method=5); open(tb,'wb').write(struct.pack('<%dh'%len(tab),*tab)); print('лист',N,H,os.path.getsize(out),'чисел',len(tab))
    if len(sys.argv)>4:
        c=300; w=Image.new('RGBA',(c*8,c*2),(94,60,52,255))
        for i,n in enumerate(ORDER):
            for j in(i+len(ORDER),i):
                if j>=len(ORDER) and n not in FOOT: continue
                q,ox,oy=S_[j]; im_=q.copy(); im_[...,3]*=.62 if j>=len(ORDER) else 1
                t=Image.fromarray((im_.clip(0,1)*255).astype('u1')); lay=Image.new('RGBA',w.size); lay.paste(t,(i%8*c+130+ox,i//8*c+190+oy)); w.alpha_composite(lay)
        w.convert('RGB').save(sys.argv[4],quality=92)
