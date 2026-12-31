# tprint.py : печать частей стоячего бойца. Каждая часть -> png (64 точки на единицу модели) + место относительно подошв + глубина для порядка слоёв
import os, sys, math, json, glob, numpy as np
from multiprocessing import Pool
from PIL import Image
from scipy.ndimage import gaussian_filter as G, distance_transform_edt as E
import ink
from ink import K,L,HOT,EMB
T=os.environ.get('OB_T','/tmp/claude-0/s/708568244548/scratchpad/ob/t/'); P_=os.environ.get('OB_P','/tmp/claude-0/s/708568244548/scratchpad/ob/p/')
U=64; HI=1/math.sin(math.radians(60)); FOOT=.5*HI                       # единица высоты даёт FOOT единиц вверх на экране
COL=dict(d=L,k=K,t=(196,150,104),a=(206,140,96),l=(250,240,216),y=(255,150,50),s=(188,214,226),emb=(255,120,40),c=(236,230,216),hot=HOT)
WHITE=.93
def role(n,c,e):
    if n.startswith(('cape','red')): return 'c'
    if n.startswith('plat'): return 's'
    if n.startswith('eye'): return 'y'
    return ink.role(n,c,e,None)
_N={}
def noise(n,seed=1):
    if n not in _N: r=np.random.RandomState(seed); w=G(r.rand(n,n),9); _N[n]=((w-w.mean())/w.std()).astype(np.float32)
    return _N[n]
def over(g,X0,Y0,H,W,M=14):                          # глубина другой части в рамке этой: где она есть и насколько близко
    J=json.load(open(T+g+'.json')); n,pc=J['n'],J['pc']; rd=lambda k:Image.open(T+g+'_%s.png'%k).convert('RGBA'); c,d=rd('c'),rd('d'); h=round(c.size[1]*HI); w=c.size[0]
    A=np.asarray(c.resize((w,h),Image.BICUBIC))[...,3]; D=np.asarray(d.resize((w,h),Image.NEAREST))[...,0]; x=round(J['x']-n/2-X0); y=round((J['y']-n/2)*HI+J['zm']*FOOT*-pc-Y0)
    a=np.zeros((H,W),bool); z=np.zeros((H,W),np.float32); x0,y0,x1,y1=max(0,x),max(0,y),min(W,x+w),min(H,y+h)
    if x1>x0 and y1>y0: a[y0:y1,x0:x1]=A[y0-y:y1-y,x0-x:x1-x]>127; z[y0:y1,x0:x1]=D[y0-y:y1-y,x0-x:x1-x]/255
    return a,z*a
def part(f,iron=.73,per=7.2,line=1.2,ring=2.1,dk=1.0,depth=300,ang=(.5,.87),under=()):
    J=json.load(open(T+f+'.json')); n,pc=J['n'],J['pc']; Z=pc/U; M=14                              # M - запас под кайму, в точках съёмки
    rd=lambda k:np.asarray(Image.open(T+f+'_%s.png'%k).convert('RGBA'))
    c,d,i=rd('c'),rd('d'),rd('i'); W=c.shape[1]; h=round(c.shape[0]*HI)
    f_=lambda a,q:np.pad(np.asarray(Image.fromarray(a).resize((W,h),q)),((M,M),(M,M),(0,0))).astype(np.float32)
    c,d,i=f_(c,Image.BICUBIC),f_(d,Image.NEAREST),f_(i,Image.NEAREST); H,W=c.shape[:2]; X0=J['x']-n/2-M; Y0=(J['y']-n/2)*HI-M+J['zm']*FOOT*-pc    # левый верх в точках съёмки от подошв
    a=c[...,3]/255; body=a>.5
    if not body.any(): return None
    near=E(~body,return_distances=False,return_indices=True); I=(c[...,:3].mean(-1)/255/np.maximum(a,.02))[near[0],near[1]]; dep=(d[...,0]/255)[near[0],near[1]]
    key=(i[...,0]*256+i[...,1]).astype(int); key[~body]=-1; mats=J['mats']; mi=((i[...,2]-4)/8).round().astype(int).clip(0,len(mats)-1)
    sh=I/WHITE; sh=G(sh,.8)+(G(sh,.8)-G(sh,7))*.8
    N=2600; w=noise(N); oy,ox=int(Y0)+N//2+700,int(X0)+N//2; w=w[oy:oy+H,ox:ox+W]; yy,xx=np.mgrid[0:H,0:W].astype(np.float32); yy+=Y0; xx+=X0
    ph=(xx*ang[0]+yy*ang[1]+G(dep,1.5)*depth*Z/2+w*1.1)/(per*Z); tri=np.abs((ph%1)-.5)*2
    rgb=np.zeros((H,W,3),np.float32); R=np.array([role(m[0],tuple(m[1:4]),m[4]) for m in mats])[mi]; ink_=np.zeros((H,W),bool)
    lit=np.clip((sh-iron)/(1.02-iron),0,1)**1.3; cut=((tri<lit*.96)&(lit>.14))|(lit>.86)
    for r in np.unique(R[body]):
        m=(R==r); s=sh*dk*(.84 if r=='c' else 1)
        if r=='k': rgb[m]=K; hi=(s>.80)&(tri>.35); rgb[m&hi]=(120,114,104); continue
        if r not in('hot','emb','c','y'): rgb[m]=K; rgb[m&cut]=COL.get(r,L); continue
        rgb[m]=COL.get(r,L)
        if r=='hot': continue
        lo={'emb':.40}.get(r,0); dark=np.clip((.86-lo-s)/.55,0,1); ink_|=m&((tri<dark*1.15-.10)|(s<.30-lo*.6))&~(s>.84)
    e=np.zeros((H,W),bool)
    for ax in(0,1): e|=key!=np.roll(key,1,ax); e|=np.abs(dep-np.roll(dep,1,ax))>.04
    ln=(E(~e)<line*Z*(.5+.12*w).clip(.35,.8))&body; inn=E(body); edge=body&(inn<line*1.15*Z); rgb[ink_|edge]=K; al=body.astype(np.float32)
    g=ln&~edge&(inn>line*3*Z); rgb[g]=np.where((sh[g]>iron*.72)[:,None],np.array(L,np.float32),np.array(K,np.float32))
    if ring: o=(~body)&(E(~body)<ring*Z); rgb[o]=L; al[o]=1
    for u in under:                                   # эту часть закрывает другая: вырезаем закрытое вместе с местом под её кайму
        A2,D2=over(u,X0,Y0,H,W); near2=A2&(D2>dep+.008)
        if near2.any(): al[near2]=0; al[(~A2)&(E(~near2)<ring*Z)]=0; body=body&(al>0)
    # в точки атласа, по целой сетке от подошв
    x0,y0=math.floor(X0/Z),math.floor(Y0/Z); x1,y1=math.ceil((X0+W)/Z),math.ceil((Y0+H)/Z); px=int(X0-x0*Z)+4; py=int(Y0-y0*Z)+4
    q=np.dstack([rgb/255*al[...,None],al,dep*body,body.astype(np.float32)]); q=np.pad(q,((py,8+int(Z)),(px,8+int(Z)),(0,0))); bx=(x0*Z-X0+px,y0*Z-Y0+py); box=(bx[0],bx[1],bx[0]+(x1-x0)*Z,bx[1]+(y1-y0)*Z)
    if box[2]>q.shape[1] or box[3]>q.shape[0]: q=np.pad(q,((0,max(0,math.ceil(box[3]-q.shape[0]))),(0,max(0,math.ceil(box[2]-q.shape[1]))),(0,0)))
    q=np.stack([np.asarray(Image.fromarray(q[...,k].astype(np.float32)).resize((x1-x0,y1-y0),Image.LANCZOS if k<4 else Image.BOX,box=box)) for k in range(6)],-1)
    A=q[...,3].clip(0,1); C=np.where(A[...,None]>.004,q[...,:3]/np.maximum(A[...,None],.004),0).clip(0,1); D=np.where(q[...,5]>.3,q[...,4]/np.maximum(q[...,5],.3),0)
    ys,xs=np.where(A>.02); y_0,y_1,x_0,x_1=ys.min(),ys.max()+1,xs.min(),xs.max()+1
    return np.dstack([C,A])[y_0:y_1,x_0:x_1],D[y_0:y_1,x_0:x_1],x0+x_0,y0+y_0
OPT=dict(cape=dict(per=7.4,line=1.3),plate=dict(iron=.55),flap=dict(per=7.0))
def one(f):
    if os.path.exists(P_+f+'.json') and os.path.getmtime(P_+f+'.json')>os.path.getmtime(T+f+'.json'): return 0
    kind,_,d=f.split('_'); by=['body0_0_'+d] if kind in('armL','armR','cape') else ['body%s_0_%s'%({'0':'0','1':'1','2':'2','3':'3','4':'0'}[kind[3]],d)] if kind.startswith('pad') else []
    if any(not os.path.exists(T+u+'.json') for u in by): return 0
    r=part(f,under=by,**OPT.get(kind,{}))
    if r is None: return 0
    im,D,x,y=r; Image.fromarray((im*255+.5).astype('u1')).save(P_+f+'.png'); Image.fromarray((D*255+.5).astype('u1')).save(P_+f+'_z.png'); json.dump(dict(x=int(x),y=int(y),w=im.shape[1],h=im.shape[0]),open(P_+f+'.json','w')); return 1
if __name__=='__main__':
    os.makedirs(P_,exist_ok=True); fs=sorted(os.path.basename(x)[:-5] for x in glob.glob(T+(sys.argv[1] if len(sys.argv)>1 else '*')+'.json'))
    with Pool(int(os.environ.get('P','2'))) as p: print('напечатано',sum(p.imap_unordered(one,fs,8)),'из',len(fs))
