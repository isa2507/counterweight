# pack.py ИГРА [номера…] : листы персонажей и таблица мест; без номеров все, с номерами строки остальных не трогает
import sys,os,base64,numpy as np
from PIL import Image
G=sys.argv[1]; R=G+'/assets/weight/rich/'; P=G+'/assets/weight/poster/'
WHO='ringer diver clock saw convict porc jester buoy founder stoker gate smith'.split(); B='b_bell b_mine b_clock b_saw b_convict b_porc b_jester b_buoy b_ladle b_coal b_gate b_anvil'.split()
POSE='stoit beg1 beg2 derzhit mah udar blok'.split(); O='out30/'
def keep(f):
    if not os.path.exists(f+'.import'): open(f+'.import','w').write('[remap]\n\nimporter="keep"\n')
def crop(im,al):
    if im is None: return None
    a=np.asarray(im)[...,al]>3
    if not a.any(): return None
    y=np.nonzero(a.any(1))[0]; x=np.nonzero(a.any(0))[0]; x0,x1,y0,y1=x[0],x[-1]+1,y[0],y[-1]+1
    return im.crop((x0,y0,x1,y1)),x0-im.width//2,y0-im.height//2
def sheet(items,mode,W=2048):                       # полками по высоте, зазор 2 точки
    items=[(i,q) for i,q in items if q]; items.sort(key=lambda e:-e[1][0].height); x=y=h=0; at={}
    for i,(im,ox,oy) in items:
        if x+im.width+2>W: x=0; y+=h+2; h=0
        at[i]=(x,y,im.width,im.height,ox,oy); x+=im.width+2; h=max(h,im.height)
    out=Image.new(mode,(W,(y+h+3)//4*4),0)
    for i,(im,ox,oy) in items: out.paste(im,at[i][:2])
    return out,at
def load(f): return Image.open(f) if os.path.exists(f) else None
def one(k):
    w,b=WHO[k],B[k]; names=[O+'%s_%s_%d'%(w,p,t) for p in POSE for t in range(24)]+[O+'%s_%d'%(b,t) for t in range(24)]
    base=lambda n:n+'.png' if os.path.exists(n+'.png') else n.replace(n.split('/')[-1].split('_')[1],'stoit') +'.png'      # поза ещё не снята: стоит обычная
    A=[(i,crop(load(base(n)),3)) for i,n in enumerate(names)]
    T=[(192+i,crop(load(base(n)[:-4]+'_t.png'),1)) for i,n in enumerate(names)]+[(384+t,crop(load(O+'%s_%d_h.png'%(b,t)),1)) for t in range(24)]
    tab=np.zeros((408,6),'<i2'); a,ma=sheet(A,'RGBA'); t,mt=sheet(T,'LA')
    for i,q in list(ma.items())+list(mt.items()): tab[i]=q
    for im,n in((a,'hero_'),(t.convert('RGBA'),'tint_')): f=R+n+w+'.webp'; im.save(f,quality=88,method=5,exact=False); keep(f); print(f[len(G):],im.size,os.path.getsize(f)//1024,'КБ')
    return base64.b64encode(tab.tobytes()).decode()
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as ex: K=[int(a) for a in sys.argv[2:]] or list(range(len(WHO))); D=dict(zip(K,ex.map(one,K)))
    F=G+'/weight/hero_map.gd'; old=[q.split('"')[1] for q in open(F) if q.startswith('\t"')]; L=[D[i] if i in D else old[i] for i in range(max(len(old),max(K)+1))]
    open(G+'/weight/hero_map.gd','w').write('class_name HeroMap\nextends RefCounted\n## Где на листах лежит каждый рисунок персонажа: [x, y, ширина, высота, сдвиг x, сдвиг y].\n## 0-167 семь поз по 24 стороны, 168-191 ядро; с 192 то же для листа с цветом игрока, с 384 жар ядра.\n## Пишет art/weight/heroes/make/pack.py, руками не править.\nconst AT := [\n'+''.join('\t"%s",\n'%x for x in L)+']\n')
