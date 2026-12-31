# Печать: из трёх съёмок вещи - оттиск в красках лиги. Краска вещи берётся по её материалу, тень режется штрихом.
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E, zoom
import os
SP=os.environ.get('PRINT_TMP','/tmp/print').rstrip('/')+'/'      # папка со снимками моделей, в репозиторий не кладём
K=(22,20,21); L=(236,226,203)
#            пол             светлее пола      вторая краска     тёмная плоскость
PAL={'cop':dict(l=(214,186,164),f=(94,60,52),t=(158,108,88),a=(178,130,108),d=(46,32,31)),
     'dok':dict(l=(196,196,168),f=(47,86,79),t=(166,146,104),a=(116,150,128),d=(24,44,42)),
     'ceh':dict(l=(206,192,152),f=(112,96,60),t=(172,152,104),a=(198,164,78),d=(48,42,30)),
     'led':dict(l=(178,208,214),f=(70,116,138),t=(120,164,180),a=(136,184,202),d=(27,49,62)),
     'gor':dict(l=(190,150,128),f=(50,38,43),t=(124,98,92),a=(150,108,92),d=(82,64,70),char=1)}
HOT=(255,120,26); EMB=(186,56,26)
def role(n,c,e,pal=None):                           # материал -> краска
    if pal and pal.get('char') and n.startswith('char'): return 't'
    if pal and pal.get('char') and n.startswith('obs'): return 'd'
    if pal and pal.get('char') and n.startswith(('soot','plate')): return 'a'
    if e>=.5: return 'hot'
    if e>0: return 'emb'
    n=n.split('.')[0]
    if n in('coal','tar','skin','char0','char1','char2','deep','dark','obs'): return 'k'
    if n in('soot','plate','cold','iron','link','depth') : return 'd'
    if n in('ice2','snow','bone','ivory','brass','edge','edge2','grey'): return 'l'
    if n in('ice','copper','copper2','patina','rope','canvas') or n.startswith('teal'): return 'a'
    return 't'
def load(p):
    c,d,i=[np.asarray(Image.open(SP+p+'_%s.png'%k)).astype(np.float32) for k in 'cdi']; mats=[l.split() for l in open(SP+p+'.txt')]
    return c,d,i,[(m[0],tuple(map(float,m[1:4])),float(m[4])) for m in mats]
def print_(p,pal,out,per=11.0,line=1.5,cols=None,ang=(.5,.87),depth=150,seed=1,dk=1.0,knock=0,iron=0):
    c,d,i,mats=load(p); a=c[...,3]/255; H,W=a.shape; Z=H/out; near=E(a<.5,return_distances=False,return_indices=True)
    I=c[...,:3].mean(-1)/255; I=I[near[0],near[1]]; dep=d[...,0]/255; dep=dep[near[0],near[1]]; body=a>.5
    key=(i[...,0]*256+i[...,1]).astype(int); key[~body]=-1; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(mats)-1)
    sh=I/np.percentile(I[body],96); sh=G(sh,.8)+(G(sh,.8)-G(sh,7))*.8
    rng=np.random.RandomState(seed); w=G(rng.rand(H,W),9); w=(w-w.mean())/w.std(); yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
    ph=(xx*ang[0]+yy*ang[1]+G(dep,1.5)*depth*Z/2+w*1.1)/(per*Z); tri=np.abs((ph%1)-.5)*2
    rgb=np.zeros((H,W,3),np.float32); full=dict(dict(l=L),**(pal or {}),k=K,hot=HOT,emb=EMB); full.update(cols or {}); R=np.array([role(*m,pal) for m in mats])[mi]
    ink=np.zeros((H,W),bool)
    if iron:                                        # чёрный чугун: свет вырезан из черноты полосами
        lit=np.clip((sh-iron)/(1.02-iron),0,1)**1.3; cut=((tri<lit*.96)&(lit>.14))|(lit>.86)
    for r in np.unique(R[body]):
        m=(R==r); s=sh*dk*(.84 if r=='c' and iron else 1)
        if r=='k': rgb[m]=K; hi=(s>.80)&(tri>.35); rgb[m&hi]=full.get('d',(70,66,66)) if pal else (120,114,104); continue
        if iron and r not in('hot','emb','c','y'): rgb[m]=K; rgb[m&cut]=full.get(r,L); continue
        rgb[m]=full.get(r,L)
        if r=='hot': continue
        lo={'d':.10,'emb':.40}.get(r,0); dark=np.clip((.86-lo-s)/.55,0,1); ink|=m&((tri<dark*1.15-.10)|(s<.30-lo*.6))&~(s>.84)
    e=np.zeros((H,W),bool)
    for ax in(0,1):
        q=key!=np.roll(key,1,ax); e|=q
        dd=np.abs(dep-np.roll(dep,1,ax)); e|=dd>.055
    ln=(E(~e)<line*Z*(.5+.12*w).clip(.35,.8))&body; edge=body&(E(body)<line*1.15*Z)
    rgb[ink|(ln if not iron else edge)|edge]=K; al=body.astype(np.float32)
    if iron: g=ln&~edge&(E(body)>line*3*Z); rgb[g]=np.where((sh[g]>iron*.72)[:,None],np.array(L,np.float32),np.array(K,np.float32))
    if knock:                                       # светлая кайма, чтобы не терялся на тёмном полу
        o=(~body)&(E(~body)<knock*Z); rgb[o]=L; al[o]=1
    q=np.dstack([rgb/255*al[...,None],al]); q=np.stack([np.asarray(Image.fromarray(q[...,k].astype(np.float32)).resize((round(out*W/H),out),Image.BOX if abs(Z-round(Z))<.01 else Image.LANCZOS)) for k in range(4)],-1).clip(0,1)
    q[...,:3]=np.where(q[...,3:]>.003,q[...,:3]/np.maximum(q[...,3:],.003),0); return q.clip(0,1)
if __name__=='__main__':
    W='cop dok ceh led gor'.split(); C='block a b iron boiler trap hot post wall'.split(); import os
    w=Image.new('RGB',(9*210,5*210),(0,0,0))
    for y,n in enumerate(W):
        w.paste(PAL[n]['f'],(0,y*210,1890,y*210+210))
        for x,k in enumerate(C):
            if not os.path.exists(SP+'k/%s_%s_c.png'%(n,k)): continue
            q=print_('k/%s_%s'%(n,k),PAL[n],320); im=Image.fromarray((q*255).astype('u1')).resize((210,210),Image.LANCZOS); w.paste(im,(x*210,y*210),im)
    w.save('ksheet.png')
    w=Image.new('RGB',(8*240,3*240),(70,116,138)); T=['t_hero','t_hero2','t_stoker','t_chainer','t_boiler','t_smith','t_arm','t_tail']+['h%d'%k for k in range(9)]+['b%d'%k for k in range(5)]
    for k,n in enumerate(T):
        q=print_('t/'+n,None,320,cols=dict(d=L,k=K,t=(196,150,104),a=(206,140,96),l=(250,240,216)) if n!='t_tail' else dict(t=L,d=L,l=L),depth=420); im=Image.fromarray((q*255).astype('u1')).resize((240,240),Image.LANCZOS); w.paste(im,(k%8*240,k//8*240),im)
    w.save('tsheet.png')
