# pr.py : печать стоячих снимков. st(p, team) -> картинка бойца
import os, sys, math, numpy as np
os.environ.setdefault('PRINT_TMP','/tmp/claude-0/s/708568244548/scratchpad/ob/tmp')
import ink
from ink import *
PITCH=60.0
_load=ink.load
def load(p):
    c,d,i,m=_load(p); k=1/math.sin(math.radians(PITCH)); H,W=c.shape[:2]; h=round(H*k)
    f=lambda a,q:np.asarray(Image.fromarray(a.astype('u1')).resize((W,h),q)).astype(np.float32)
    # обратно в квадрат: по высоте вещь теперь выше
    c,d,i=f(c,Image.LANCZOS),f(d,Image.NEAREST),f(i,Image.NEAREST); pad=(h-W)//2
    if pad>0: z=lambda a:np.pad(a,((0,0),(pad,h-W-pad),(0,0))); c,d,i=z(c),z(d),z(i)
    return c,d,i,m
ink.load=load
_role=ink.role
def role(n,c,e,pal=None):
    if n.startswith('cape'): return 'c'
    if n.startswith('red'): return 'c'
    if n.startswith('plat'): return 's'
    if n.startswith('eye'): return 'y'
    return _role(n,c,e,pal)
ink.role=role
MANC=dict(d=L,k=K,t=(196,150,104),a=(206,140,96),l=(250,240,216),y=(255,150,50),s=(188,214,226),emb=(255,120,40))
def man(p,out,team,**k):
    q=dict(iron=.60,per=9,line=1.35,knock=3.2); q.update(k); return ink.print_('m/'+p,None,out,cols=dict(MANC,c=team),depth=420,**q)
def kit(p,pal,out,**k): return ink.print_('k/'+p,PAL[pal],out,**k)
if __name__=='__main__':
    q=man('a0',640,(74,163,255)); im=Image.fromarray((q*255).astype('u1')); bg=Image.new('RGBA',im.size,(94,60,52,255)); bg.alpha_composite(im); bg.save(sys.argv[1])
